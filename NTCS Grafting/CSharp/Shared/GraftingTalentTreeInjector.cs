using System;
using System.Collections.Generic;
using System.Collections.Immutable;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Xml.Linq;
using Barotrauma;
using Microsoft.Xna.Framework;

namespace NTCSGrafting
{
    /// <summary>
    /// Adds the "grafter" specialization to whatever medicaldoctor talent tree is loaded,
    /// instead of overriding the whole tree in XML. That lets Grafting coexist with mods
    /// that replace the medic tree themselves (Baroverhaul and its patches).
    ///
    /// Mods like "Parallel Unlock" give every job a tree containing every job's branches.
    /// Grafter goes wherever the medic's branches go, so with those it is added to every
    /// job tree that contains all of the medic tree's specializations.
    ///
    /// The game stores talent trees in readonly immutable fields, so the new subtree and
    /// the updated block lists are written with reflection. Everything is put back in
    /// Dispose so a disabled/reloaded Grafting doesn't leave a patched tree behind.
    /// </summary>
    public sealed class GraftingTalentTreeInjector : IAssemblyPlugin
    {
        private const string LogPrefix = "[NTCS Grafting] ";
        private const string SubTreeFile = "Talents/GrafterSubTree.xml";
        private static readonly Identifier MedicJobId = "medicaldoctor".ToIdentifier();
        private static readonly Identifier GrafterId = "grafter".ToIdentifier();

        private sealed class PatchedTree
        {
            public TalentTree Tree;
            public ImmutableArray<TalentSubTree> OriginalSubTrees;
            public ImmutableHashSet<Identifier> OriginalTreeTalents;
            public readonly Dictionary<TalentSubTree, ImmutableHashSet<Identifier>> OriginalBlocks = new();
        }

        private readonly List<PatchedTree> patchedTrees = new();

        public void PreInitPatching() { }

        public void Initialize()
        {
            Log("Plugin loaded.", Color.LightGray);
        }

        public void OnLoadCompleted()
        {
            try
            {
                Inject();
            }
            catch (Exception e)
            {
                Restore();
                LuaCsSetup.PrintCsError(LogPrefix + Side + "Failed to add the grafter talents to the talent trees: " + e);
            }
        }

        public void Dispose()
        {
            Restore();
        }

        private void Inject()
        {
            if (!TalentTree.JobTalentTrees.TryGet(MedicJobId, out TalentTree medicTree))
            {
                Log($"No talent tree for job '{MedicJobId}', nothing to do.", Color.Orange);
                return;
            }

            ContentPackage package = FindOwnPackage();
            if (package == null)
            {
                LuaCsSetup.PrintCsError(LogPrefix + Side + $"Couldn't find an enabled package containing {SubTreeFile}.");
                return;
            }

            // The medic tree, plus any other job tree that carries all of the medic's
            // specializations (Parallel Unlock style). Without such a mod that's just the medic.
            HashSet<Identifier> medicSpecializations = medicTree.TalentSubTrees
                .Where(st => st.Type == TalentTreeType.Specialization && st.Identifier != GrafterId)
                .Select(st => st.Identifier)
                .ToHashSet();
            List<TalentTree> targets = TalentTree.JobTalentTrees
                .Where(t => t == medicTree ||
                    (medicSpecializations.Count > 0 &&
                     medicSpecializations.IsSubsetOf(t.TalentSubTrees.Select(st => st.Identifier))))
                .ToList();

            foreach (TalentTree tree in targets)
            {
                if (tree.TalentSubTrees.Any(st => st.Identifier == GrafterId))
                {
                    Log($"The {tree.Identifier} tree already has a grafter subtree, skipping it.", Color.LightGray);
                    continue;
                }
                InjectInto(tree, package);
            }

            // Also add it to the base (non-override) medic tree, i.e. vanilla's when a mod
            // overrides the medic tree. The game doesn't use that tree while it's overridden, so
            // this changes nothing in gameplay, but UIs that work out which job a branch belongs
            // to look at the base trees first. Enhanced Talent Tree does that, and without this it
            // can't tell where grafter belongs once it's in every job's tree (Parallel Unlock),
            // so it lists grafter under the viewing character's own job.
            // This is cosmetic, so a failure here must not roll back the real patches above.
            try
            {
                TalentTree baseMedicTree = TalentTree.JobTalentTrees.AllPrefabs
                    .FirstOrDefault(kvp => kvp.Key == MedicJobId).Value?.BasePrefab;
                if (baseMedicTree == null)
                {
                    Log("No base medicaldoctor tree found; menus may list grafter under other jobs.", Color.Orange);
                }
                else if (!targets.Contains(baseMedicTree) &&
                    !baseMedicTree.TalentSubTrees.Any(st => st.Identifier == GrafterId))
                {
                    InjectInto(baseMedicTree, package, "base ");
                }
            }
            catch (Exception e)
            {
                LuaCsSetup.PrintCsError(LogPrefix + Side + "Couldn't add grafter to the base medic tree " +
                    "(only affects which job menus list it under): " + e);
            }
        }

        private void InjectInto(TalentTree tree, ContentPackage package, string label = "")
        {
            List<TalentSubTree> specializations = tree.TalentSubTrees
                .Where(st => st.Type == TalentTreeType.Specialization)
                .ToList();
            HashSet<Identifier> treeIds = tree.TalentSubTrees.Select(st => st.Identifier).ToHashSet();

            // Grafter takes the same prerequisites as the tree's other specializations
            // (e.g. medical_primary in vanilla, nothing in Baroverhaul).
            List<Identifier> requires = specializations
                .SelectMany(st => st.RequiredTrees)
                .Where(treeIds.Contains)
                .Distinct()
                .ToList();
            // Follow the tree's own convention: only specializations that are mutually exclusive
            // with others (block at least one) exclude grafter. Vanilla/Baroverhaul: all of them.
            // Parallel Unlock: none, since it lets you take every branch.
            List<TalentSubTree> exclusive = specializations.Where(st => !st.BlockedTrees.IsEmpty).ToList();
            List<Identifier> blocks = exclusive.Select(st => st.Identifier).ToList();

            // A fresh subtree per tree, since requires/blocks can differ between trees.
            XElement element = XDocument.Load(Path.Combine(package.Dir, SubTreeFile)).Root;
            element.SetAttributeValue("requires", string.Join(",", requires));
            element.SetAttributeValue("blocks", string.Join(",", blocks));
            TalentSubTree grafter = new TalentSubTree(new ContentXElement(package, element));

            PatchedTree patch = new PatchedTree
            {
                Tree = tree,
                OriginalSubTrees = tree.TalentSubTrees,
                OriginalTreeTalents = tree.AllTalentIdentifiers
            };
            patchedTrees.Add(patch);

            // Blocking only works when the *other* subtree lists the target, so each of those
            // specializations has to block grafter too.
            foreach (TalentSubTree st in exclusive)
            {
                patch.OriginalBlocks[st] = st.BlockedTrees;
                SetField(st, nameof(TalentSubTree.BlockedTrees), st.BlockedTrees.Add(GrafterId));
            }
            SetField(tree, nameof(TalentTree.TalentSubTrees), patch.OriginalSubTrees.Add(grafter));
            SetField(tree, nameof(TalentTree.AllTalentIdentifiers), patch.OriginalTreeTalents.Union(grafter.AllTalentIdentifiers));

            string blocksText = blocks.Count == 0 ? "none" : string.Join(", ", blocks);
            string requiresText = requires.Count == 0 ? "none" : string.Join(", ", requires);
            Log($"Added grafter to the {label}{tree.Identifier} tree from '{tree.ContentFile?.ContentPackage?.Name ?? "unknown"}' " +
                $"(blocks: {blocksText}; requires: {requiresText})", Color.LightGreen);
        }

        private void Restore()
        {
            foreach (PatchedTree patch in patchedTrees)
            {
                foreach (var (subTree, blocked) in patch.OriginalBlocks)
                {
                    SetField(subTree, nameof(TalentSubTree.BlockedTrees), blocked);
                }
                SetField(patch.Tree, nameof(TalentTree.TalentSubTrees), patch.OriginalSubTrees);
                SetField(patch.Tree, nameof(TalentTree.AllTalentIdentifiers), patch.OriginalTreeTalents);
            }
            patchedTrees.Clear();
        }

        private static ContentPackage FindOwnPackage()
        {
            return ContentPackageManager.EnabledPackages.All
                .FirstOrDefault(p => File.Exists(Path.Combine(p.Dir, SubTreeFile)));
        }

        private static void SetField(object target, string fieldName, object value)
        {
            FieldInfo field = target.GetType().GetField(fieldName, BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic)
                ?? throw new MissingFieldException(target.GetType().FullName, fieldName);
            field.SetValue(target, value);
        }

        // "DedicatedServer" on the server, "Barotrauma" on the client.
        private static readonly string Side = "(" + typeof(GameMain).Assembly.GetName().Name + ") ";

        // LuaCs's logger, unlike DebugConsole.NewMessage, also forwards server-side messages
        // to the host's console (shown with an [SV] tag).
        private static void Log(string message, Color color)
        {
            LuaCsSetup.PrintCsMessage(LogPrefix + Side + message);
        }
    }
}

using System.Text.RegularExpressions;
using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Data;
using TutorSetu.API.Models;

namespace TutorSetu.API.Services;

public static class CatalogTaxonomySeeder
{
    public static string Slugify(string text)
    {
        var s = Regex.Replace(text.Trim().ToLowerInvariant(), @"[^a-z0-9]+", "-").Trim('-');
        return string.IsNullOrEmpty(s) ? "folder" : s;
    }

    public static string NormalizeScope(string? scope)
    {
        var s = (scope ?? "BOTH").Trim().ToUpperInvariant();
        return s is "BATCH" or "TEST_SERIES" or "BOTH" ? s : "BOTH";
    }

    public static string NormalizeTestType(string? raw)
    {
        var s = (raw ?? "MOCK_TEST").Trim().ToUpperInvariant().Replace(' ', '_').Replace('-', '_');
        if (s is "SUBJECT_WISE_TEST" or "CHAPTER_WISE" or "SUBJECT_WISE" or "CHAPTER_WISE_TEST")
            return "SUBJECT_WISE_TEST";
        if (s is "PYQ_TEST" or "PYQ" or "PREVIOUS_YEAR" or "PREVIOUS_YEAR_PYQ")
            return "PYQ_TEST";
        return "MOCK_TEST";
    }

    public static async Task RebuildPathsAsync(TutorSetuDbContext db)
    {
        var all = await db.CatalogTaxonomyNodes.IgnoreQueryFilters().ToListAsync();
        var map = all.ToDictionary(n => n.Id);
        foreach (var node in all)
        {
            var names = new List<string>();
            var slugs = new List<string>();
            var cur = node;
            var guard = 0;
            while (cur != null && guard++ < 25)
            {
                names.Add(cur.Name.Trim());
                slugs.Add(Slugify(cur.Name));
                if (cur.ParentId.HasValue && map.TryGetValue(cur.ParentId.Value, out var parent))
                    cur = parent;
                else
                    cur = null;
            }
            names.Reverse();
            slugs.Reverse();
            node.FullPath = string.Join(" > ", names);
            node.SlugPath = string.Join("/", slugs);
        }
        await db.SaveChangesAsync();
    }

    public static async Task SeedIfEmptyAsync(TutorSetuDbContext db)
    {
        var anyExists = await db.CatalogTaxonomyNodes.IgnoreQueryFilters().AnyAsync();
        if (anyExists) return;

        var tree = new (string Tab, (string L1, (string L2, string[] Stages)[] L2s)[] L1s)[]
        {
            ("Academic & Entrance", new[]
            {
                ("School Academics (Class 1 to 8)", new[]
                {
                    ("Class 1 to 5", new[] { "All Subjects", "Maths & Science", "English & Hindi" }),
                    ("Class 6", new[] { "All Subjects", "Maths", "Science", "English & Social" }),
                    ("Class 7", new[] { "All Subjects", "Maths", "Science", "English & Social" }),
                    ("Class 8", new[] { "All Subjects", "Maths", "Science", "Olympiad Foundation" })
                }),
                ("Secondary School (Class 9 & 10)", new[]
                {
                    ("Class 9", new[] { "All Subjects", "Maths & Science", "Foundation (JEE/NEET)" }),
                    ("Class 10 (Board)", new[] { "CBSE Board", "UP / State Board", "ICSE Board", "Foundation" })
                }),
                ("Senior Secondary (Class 11 & 12)", new[]
                {
                    ("Class 11 — Science", new[] { "PCM (Physics, Chemistry, Maths)", "PCB (Physics, Chemistry, Biology)", "PCMB" }),
                    ("Class 11 — Commerce", new[] { "Accountancy & Business", "Economics & Maths", "Complete Commerce" }),
                    ("Class 11 — Arts / Humanities", new[] { "History & Polity", "Geography & Economics", "Complete Arts" }),
                    ("Class 12 (Board) — Science", new[] { "PCM (Physics, Chemistry, Maths)", "PCB (Physics, Chemistry, Biology)", "PCMB" }),
                    ("Class 12 (Board) — Commerce", new[] { "Accountancy & Business", "Economics & Maths", "Complete Commerce" }),
                    ("Class 12 (Board) — Arts / Humanities", new[] { "History & Polity", "Geography & Economics", "Complete Arts" })
                }),
                ("Engineering Entrance (JEE)", new[]
                {
                    ("JEE Main", new[] { "Class 11 Batch", "Class 12 Batch", "Dropper / Target", "Crash Course" }),
                    ("JEE Advanced", new[] { "Class 11 + 12 Integrated", "Dropper / Target", "Rank Booster" })
                }),
                ("Medical Entrance (NEET)", new[]
                {
                    ("NEET UG", new[] { "Class 11 Batch", "Class 12 Batch", "Dropper / Target", "NCERT Booster" })
                }),
                ("CUET & University Entrance", new[]
                {
                    ("CUET UG", new[] { "Science Domain", "Commerce Domain", "Humanities Domain", "General Test & Language" })
                })
            }),
            ("UPSC & State PCS", new[]
            {
                ("UPSC Civil Services (IAS/IPS)", new[]
                {
                    ("Prelims", Array.Empty<string>()),
                    ("Mains (GS 1-4)", Array.Empty<string>()),
                    ("CSAT", Array.Empty<string>()),
                    ("Optional Subjects", Array.Empty<string>()),
                    ("Foundation Batch", Array.Empty<string>())
                }),
                ("UPPCS", new[]
                {
                    ("Prelims", Array.Empty<string>()),
                    ("Mains", Array.Empty<string>()),
                    ("UP Special", Array.Empty<string>())
                }),
                ("BPSC", new[]
                {
                    ("Prelims", Array.Empty<string>()),
                    ("Mains", Array.Empty<string>()),
                    ("Bihar Special", Array.Empty<string>())
                }),
                ("MPPSC", new[]
                {
                    ("Prelims", Array.Empty<string>()),
                    ("Mains", Array.Empty<string>())
                }),
                ("RPSC / RAS", new[]
                {
                    ("Prelims", Array.Empty<string>()),
                    ("Mains", Array.Empty<string>())
                }),
                ("NDA / CDS / CAPF", new[]
                {
                    ("NDA Written", Array.Empty<string>()),
                    ("CDS", Array.Empty<string>()),
                    ("CAPF AC", Array.Empty<string>()),
                    ("SSB Interview", Array.Empty<string>())
                })
            }),
            ("One-Day Exams", new[]
            {
                ("SSC Exams", new[]
                {
                    ("SSC CGL", Array.Empty<string>()),
                    ("SSC CHSL", Array.Empty<string>()),
                    ("SSC MTS", Array.Empty<string>()),
                    ("SSC GD", Array.Empty<string>()),
                    ("SSC CPO", Array.Empty<string>())
                }),
                ("Police & Defence", new[]
                {
                    ("UP Police Constable", Array.Empty<string>()),
                    ("UP Police SI", Array.Empty<string>()),
                    ("Delhi Police", Array.Empty<string>()),
                    ("Bihar Police", Array.Empty<string>()),
                    ("Agniveer", Array.Empty<string>())
                }),
                ("Railways (RRB)", new[]
                {
                    ("RRB NTPC", Array.Empty<string>()),
                    ("RRB Group D", Array.Empty<string>()),
                    ("RRB ALP", Array.Empty<string>()),
                    ("RRB JE", Array.Empty<string>())
                }),
                ("Banking & Insurance", new[]
                {
                    ("IBPS PO / Clerk", Array.Empty<string>()),
                    ("SBI PO / Clerk", Array.Empty<string>()),
                    ("RRB PO / Clerk", Array.Empty<string>()),
                    ("LIC AAO", Array.Empty<string>())
                }),
                ("Teaching Exams (TET/CTET)", new[]
                {
                    ("CTET Paper 1 & 2", Array.Empty<string>()),
                    ("UPTET", Array.Empty<string>()),
                    ("Super TET", Array.Empty<string>()),
                    ("KVS / NVS / DSSSB", Array.Empty<string>())
                }),
                ("State UPSSSC / Others", new[]
                {
                    ("UPSSSC PET", Array.Empty<string>()),
                    ("UP Lekhpal", Array.Empty<string>()),
                    ("VDO", Array.Empty<string>()),
                    ("RO / ARO", Array.Empty<string>())
                })
            })
        };

        for (int tIdx = 0; tIdx < tree.Length; tIdx++)
        {
            var (tabName, l1s) = tree[tIdx];
            var tabNode = new CatalogTaxonomyNode
            {
                ParentId = null,
                Name = tabName,
                SlugPath = Slugify(tabName),
                FullPath = tabName,
                Scope = "BOTH",
                AccentColor = "#0A1F5C",
                SortOrder = tIdx + 1,
                IsActive = true
            };
            db.CatalogTaxonomyNodes.Add(tabNode);
            await db.SaveChangesAsync();

            for (int i1 = 0; i1 < l1s.Length; i1++)
            {
                var (l1Name, l2s) = l1s[i1];
                var l1Path = $"{tabNode.FullPath} > {l1Name}";
                var l1Slug = $"{tabNode.SlugPath}/{Slugify(l1Name)}";
                var l1Node = new CatalogTaxonomyNode
                {
                    ParentId = tabNode.Id,
                    Name = l1Name,
                    SlugPath = l1Slug,
                    FullPath = l1Path,
                    Scope = "BOTH",
                    AccentColor = "#FF6B00",
                    SortOrder = i1 + 1,
                    IsActive = true
                };
                db.CatalogTaxonomyNodes.Add(l1Node);
                await db.SaveChangesAsync();

                for (int i2 = 0; i2 < l2s.Length; i2++)
                {
                    var (l2Name, stages) = l2s[i2];
                    var l2Path = $"{l1Path} > {l2Name}";
                    var l2Slug = $"{l1Slug}/{Slugify(l2Name)}";
                    var l2Node = new CatalogTaxonomyNode
                    {
                        ParentId = l1Node.Id,
                        Name = l2Name,
                        SlugPath = l2Slug,
                        FullPath = l2Path,
                        Scope = "BOTH",
                        AccentColor = "#1652E6",
                        SortOrder = i2 + 1,
                        IsActive = true
                    };
                    db.CatalogTaxonomyNodes.Add(l2Node);
                    await db.SaveChangesAsync();

                    for (int i3 = 0; i3 < stages.Length; i3++)
                    {
                        var stName = stages[i3];
                        db.CatalogTaxonomyNodes.Add(new CatalogTaxonomyNode
                        {
                            ParentId = l2Node.Id,
                            Name = stName,
                            SlugPath = $"{l2Slug}/{Slugify(stName)}",
                            FullPath = $"{l2Path} > {stName}",
                            Scope = "BOTH",
                            AccentColor = "#14A44D",
                            SortOrder = i3 + 1,
                            IsActive = true
                        });
                    }
                    if (stages.Length > 0)
                        await db.SaveChangesAsync();
                }
            }
        }
    }
}

using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Data;
using TutorSetu.API.Models;
using TutorSetu.API.Services;

namespace TutorSetu.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class CatalogController : ControllerBase
{
    private readonly TutorSetuDbContext _db;

    public CatalogController(TutorSetuDbContext db) => _db = db;

    public class TaxonomyTreeNodeDto
    {
        public ulong Id { get; set; }
        public ulong? ParentId { get; set; }
        public string Name { get; set; } = string.Empty;
        public string SlugPath { get; set; } = string.Empty;
        public string FullPath { get; set; } = string.Empty;
        public string Scope { get; set; } = "BOTH";
        public string? ThumbnailUrl { get; set; }
        public string? AccentColor { get; set; }
        public int SortOrder { get; set; }
        public bool IsActive { get; set; }
        public int BatchCount { get; set; }
        public int TestSeriesCount { get; set; }
        public int ItemCount { get; set; }
        public List<TaxonomyTreeNodeDto> Children { get; set; } = new();
    }

    [AllowAnonymous]
    [HttpGet("taxonomy-tree")]
    public async Task<IActionResult> GetTaxonomyTree([FromQuery] string scope = "BOTH")
    {
        var normScope = CatalogTaxonomySeeder.NormalizeScope(scope);

        var activeNodes = await _db.CatalogTaxonomyNodes.AsNoTracking()
            .Where(n => n.IsActive)
            .OrderBy(n => n.SortOrder)
            .ThenBy(n => n.Id)
            .ToListAsync();

        if (normScope == "BATCH")
            activeNodes = activeNodes.Where(n => n.Scope == "BOTH" || n.Scope == "BATCH").ToList();
        else if (normScope == "TEST_SERIES")
            activeNodes = activeNodes.Where(n => n.Scope == "BOTH" || n.Scope == "TEST_SERIES").ToList();

        var batches = await _db.CourseBatches.AsNoTracking()
            .Where(b => b.IsActive)
            .Select(b => new { b.TaxonomyPath, b.CategoryName, b.SubCategoryName, b.ClassGrade })
            .ToListAsync();

        var seriesList = await _db.WeeklyMockTests.AsNoTracking()
            .Where(t => t.IsActive && t.TestSeriesId == null)
            .Select(t => new { t.TaxonomyPath, t.CategoryName, t.SubCategoryName, t.ClassGrade })
            .ToListAsync();

        bool MatchesNode(CatalogTaxonomyNode node, string? taxPath, string? cat, string? sub, string? cls)
        {
            var fp = node.FullPath.ToLowerInvariant();
            var nm = node.Name.ToLowerInvariant();
            if (!string.IsNullOrWhiteSpace(taxPath))
            {
                var tp = taxPath.Trim().ToLowerInvariant();
                if (tp == fp || tp.StartsWith(fp + " > ") || tp.Contains(nm)) return true;
            }
            var hay = $"{cat} {sub} {cls}".ToLowerInvariant();
            return !string.IsNullOrWhiteSpace(nm) && hay.Contains(nm);
        }

        var dtoMap = activeNodes.ToDictionary(
            n => n.Id,
            n =>
            {
                var bCnt = batches.Count(b => MatchesNode(n, b.TaxonomyPath, b.CategoryName, b.SubCategoryName, b.ClassGrade));
                var tCnt = seriesList.Count(t => MatchesNode(n, t.TaxonomyPath, t.CategoryName, t.SubCategoryName, t.ClassGrade));
                return new TaxonomyTreeNodeDto
                {
                    Id = n.Id,
                    ParentId = n.ParentId,
                    Name = n.Name,
                    SlugPath = n.SlugPath,
                    FullPath = n.FullPath,
                    Scope = n.Scope,
                    ThumbnailUrl = n.ThumbnailUrl,
                    AccentColor = n.AccentColor,
                    SortOrder = n.SortOrder,
                    IsActive = n.IsActive,
                    BatchCount = bCnt,
                    TestSeriesCount = tCnt,
                    ItemCount = normScope == "BATCH" ? bCnt : normScope == "TEST_SERIES" ? tCnt : (bCnt + tCnt)
                };
            });

        var roots = new List<TaxonomyTreeNodeDto>();
        foreach (var node in activeNodes)
        {
            var dto = dtoMap[node.Id];
            if (node.ParentId.HasValue && dtoMap.TryGetValue(node.ParentId.Value, out var parentDto))
                parentDto.Children.Add(dto);
            else if (!node.ParentId.HasValue)
                roots.Add(dto);
        }

        return Ok(new
        {
            scope = normScope,
            totalNodes = activeNodes.Count,
            tree = roots
        });
    }
}

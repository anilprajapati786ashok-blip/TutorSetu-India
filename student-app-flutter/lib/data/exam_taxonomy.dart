class ExamLevel2Folder {
  final String title;
  final List<String> stages;
  const ExamLevel2Folder(this.title, [this.stages = const []]);
}

class ExamLevel1Folder {
  final String title;
  final List<ExamLevel2Folder> subFolders;
  const ExamLevel1Folder(this.title, this.subFolders);
}

class ExamTopTab {
  final String title;
  final List<ExamLevel1Folder> folders;
  const ExamTopTab(this.title, this.folders);
}

class TaxonomySearchHit {
  final int tabIndex;
  final int? l1Index;
  final int? l2Index;
  final String? stage;
  final String breadcrumb;
  final String label;

  const TaxonomySearchHit({
    required this.tabIndex,
    this.l1Index,
    this.l2Index,
    this.stage,
    required this.breadcrumb,
    required this.label,
  });
}

const List<ExamTopTab> kExamTaxonomy = [
  ExamTopTab('Academic & Entrance', [
    ExamLevel1Folder('School Academics (Class 1 to 8)', [
      ExamLevel2Folder('Class 1 to 5', ['All Subjects', 'Maths & Science', 'English & Hindi']),
      ExamLevel2Folder('Class 6', ['All Subjects', 'Maths', 'Science', 'English & Social']),
      ExamLevel2Folder('Class 7', ['All Subjects', 'Maths', 'Science', 'English & Social']),
      ExamLevel2Folder('Class 8', ['All Subjects', 'Maths', 'Science', 'Olympiad Foundation']),
    ]),
    ExamLevel1Folder('Secondary School (Class 9 & 10)', [
      ExamLevel2Folder('Class 9', ['All Subjects', 'Maths & Science', 'Foundation (JEE/NEET)']),
      ExamLevel2Folder('Class 10 (Board)', ['CBSE Board', 'UP / State Board', 'ICSE Board', 'Foundation']),
    ]),
    ExamLevel1Folder('Senior Secondary (Class 11 & 12)', [
      ExamLevel2Folder('Class 11 — Science', ['PCM (Physics, Chemistry, Maths)', 'PCB (Physics, Chemistry, Biology)', 'PCMB']),
      ExamLevel2Folder('Class 11 — Commerce', ['Accountancy & Business', 'Economics & Maths', 'Complete Commerce']),
      ExamLevel2Folder('Class 11 — Arts / Humanities', ['History & Polity', 'Geography & Economics', 'Complete Arts']),
      ExamLevel2Folder('Class 12 (Board) — Science', ['PCM (Physics, Chemistry, Maths)', 'PCB (Physics, Chemistry, Biology)', 'PCMB']),
      ExamLevel2Folder('Class 12 (Board) — Commerce', ['Accountancy & Business', 'Economics & Maths', 'Complete Commerce']),
      ExamLevel2Folder('Class 12 (Board) — Arts / Humanities', ['History & Polity', 'Geography & Economics', 'Complete Arts']),
    ]),
    ExamLevel1Folder('Engineering Entrance (JEE)', [
      ExamLevel2Folder('JEE Main', ['Class 11 Batch', 'Class 12 Batch', 'Dropper / Target', 'Crash Course']),
      ExamLevel2Folder('JEE Advanced', ['Class 11 + 12 Integrated', 'Dropper / Target', 'Rank Booster']),
    ]),
    ExamLevel1Folder('Medical Entrance (NEET)', [
      ExamLevel2Folder('NEET UG', ['Class 11 Batch', 'Class 12 Batch', 'Dropper / Target', 'NCERT Booster']),
    ]),
    ExamLevel1Folder('CUET & University Entrance', [
      ExamLevel2Folder('CUET UG', ['Science Domain', 'Commerce Domain', 'Humanities Domain', 'General Test & Language']),
    ]),
  ]),
  ExamTopTab('UPSC & State PCS', [
    ExamLevel1Folder('UPSC Civil Services (IAS/IPS)', [
      ExamLevel2Folder('Prelims'),
      ExamLevel2Folder('Mains (GS 1-4)'),
      ExamLevel2Folder('CSAT'),
      ExamLevel2Folder('Optional Subjects'),
      ExamLevel2Folder('Foundation Batch'),
    ]),
    ExamLevel1Folder('UPPCS', [
      ExamLevel2Folder('Prelims'),
      ExamLevel2Folder('Mains'),
      ExamLevel2Folder('UP Special'),
    ]),
    ExamLevel1Folder('BPSC', [
      ExamLevel2Folder('Prelims'),
      ExamLevel2Folder('Mains'),
      ExamLevel2Folder('Bihar Special'),
    ]),
    ExamLevel1Folder('MPPSC', [
      ExamLevel2Folder('Prelims'),
      ExamLevel2Folder('Mains'),
    ]),
    ExamLevel1Folder('RPSC / RAS', [
      ExamLevel2Folder('Prelims'),
      ExamLevel2Folder('Mains'),
    ]),
    ExamLevel1Folder('NDA / CDS / CAPF', [
      ExamLevel2Folder('NDA Written'),
      ExamLevel2Folder('CDS'),
      ExamLevel2Folder('CAPF AC'),
      ExamLevel2Folder('SSB Interview'),
    ]),
  ]),
  ExamTopTab('One-Day Exams', [
    ExamLevel1Folder('SSC Exams', [
      ExamLevel2Folder('SSC CGL'),
      ExamLevel2Folder('SSC CHSL'),
      ExamLevel2Folder('SSC MTS'),
      ExamLevel2Folder('SSC GD'),
      ExamLevel2Folder('SSC CPO'),
    ]),
    ExamLevel1Folder('Police & Defence', [
      ExamLevel2Folder('UP Police Constable'),
      ExamLevel2Folder('UP Police SI'),
      ExamLevel2Folder('Delhi Police'),
      ExamLevel2Folder('Bihar Police'),
      ExamLevel2Folder('Agniveer'),
    ]),
    ExamLevel1Folder('Railways (RRB)', [
      ExamLevel2Folder('RRB NTPC'),
      ExamLevel2Folder('RRB Group D'),
      ExamLevel2Folder('RRB ALP'),
      ExamLevel2Folder('RRB JE'),
    ]),
    ExamLevel1Folder('Banking & Insurance', [
      ExamLevel2Folder('IBPS PO / Clerk'),
      ExamLevel2Folder('SBI PO / Clerk'),
      ExamLevel2Folder('RRB PO / Clerk'),
      ExamLevel2Folder('LIC AAO'),
    ]),
    ExamLevel1Folder('Teaching Exams (TET/CTET)', [
      ExamLevel2Folder('CTET Paper 1 & 2'),
      ExamLevel2Folder('UPTET'),
      ExamLevel2Folder('Super TET'),
      ExamLevel2Folder('KVS / NVS / DSSSB'),
    ]),
    ExamLevel1Folder('State UPSSSC / Others', [
      ExamLevel2Folder('UPSSSC PET'),
      ExamLevel2Folder('UP Lekhpal'),
      ExamLevel2Folder('VDO'),
      ExamLevel2Folder('RO / ARO'),
    ]),
  ]),
];

List<TaxonomySearchHit> searchExamTaxonomy(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final hits = <TaxonomySearchHit>[];
  for (int ti = 0; ti < kExamTaxonomy.length; ti++) {
    final tab = kExamTaxonomy[ti];
    for (int i1 = 0; i1 < tab.folders.length; i1++) {
      final f1 = tab.folders[i1];
      if (f1.title.toLowerCase().contains(q)) {
        hits.add(TaxonomySearchHit(
          tabIndex: ti,
          l1Index: i1,
          breadcrumb: tab.title,
          label: f1.title,
        ));
      }
      for (int i2 = 0; i2 < f1.subFolders.length; i2++) {
        final f2 = f1.subFolders[i2];
        if (f2.title.toLowerCase().contains(q)) {
          hits.add(TaxonomySearchHit(
            tabIndex: ti,
            l1Index: i1,
            l2Index: i2,
            breadcrumb: '${tab.title} > ${f1.title}',
            label: f2.title,
          ));
        }
        for (final st in f2.stages) {
          if (st.toLowerCase().contains(q)) {
            hits.add(TaxonomySearchHit(
              tabIndex: ti,
              l1Index: i1,
              l2Index: i2,
              stage: st,
              breadcrumb: '${tab.title} > ${f1.title} > ${f2.title}',
              label: st,
            ));
          }
        }
      }
    }
  }
  return hits;
}

bool itemMatchesTaxonomySelection(
  Map<String, dynamic> item, {
  required String tabTitle,
  String? l1Title,
  String? l2Title,
  String? stageTitle,
}) {
  final tax = (item['taxonomyPath'] ?? '').toString().toLowerCase();
  final cat = (item['categoryName'] ?? '').toString().toLowerCase();
  final sub = (item['subCategoryName'] ?? '').toString().toLowerCase();
  final cls = (item['classGrade'] ?? '').toString().toLowerCase();
  final title = (item['title'] ?? '').toString().toLowerCase();
  final subj = (item['subject'] ?? '').toString().toLowerCase();
  final hay = '$tax | $cat | $sub | $cls | $title | $subj';

  if (tax.isNotEmpty) {
    final targetParts = <String>[
      tabTitle,
      if (l1Title != null) l1Title,
      if (l2Title != null) l2Title,
      if (stageTitle != null) stageTitle,
    ].map((e) => e.toLowerCase()).toList();
    if (targetParts.every((p) => tax.contains(p))) return true;
  }

  String normToken(String raw) => raw
      .replaceAll('(Board)', '')
      .replaceAll('UG', '')
      .replaceAll('Civil Services (IAS/IPS)', 'UPSC')
      .trim()
      .toLowerCase();

  if (stageTitle != null && stageTitle.isNotEmpty) {
    final sNorm = normToken(stageTitle);
    if (hay.contains(sNorm)) return true;
    // Allow Stage to fall back cleanly if item matches parent L2 directly without stage specified
    if (l2Title != null && l2Title.isNotEmpty) {
      final l2Norm = normToken(l2Title);
      if ((sub.isNotEmpty && sub.contains(l2Norm)) || (cls.isNotEmpty && cls.contains(l2Norm))) {
        return true;
      }
    }
    return false;
  }

  if (l2Title != null && l2Title.isNotEmpty) {
    final l2Norm = normToken(l2Title);
    if (hay.contains(l2Norm)) return true;
    // Class 1 to 5 fallback
    if (l2Title.contains('1 to 5') && hay.contains('class 1-5')) return true;
    // UPPCS / BPSC / UP Police aliases
    if (l1Title != null && hay.contains(normToken(l1Title)) && hay.contains(l2Norm)) return true;
    return false;
  }

  if (l1Title != null && l1Title.isNotEmpty) {
    return hay.contains(normToken(l1Title));
  }

  return hay.contains(tabTitle.toLowerCase());
}

class DynamicTaxonomyNode {
  final int id;
  final int? parentId;
  final String name;
  final String fullPath;
  final String scope;
  final String? thumbnailUrl;
  final String? accentColor;
  final int itemCount;
  final List<DynamicTaxonomyNode> children;

  const DynamicTaxonomyNode({
    required this.id,
    this.parentId,
    required this.name,
    required this.fullPath,
    this.scope = 'BOTH',
    this.thumbnailUrl,
    this.accentColor,
    this.itemCount = 0,
    this.children = const [],
  });

  factory DynamicTaxonomyNode.fromJson(Map<String, dynamic> json) {
    final rawChildren = (json['children'] as List<dynamic>?) ?? const [];
    return DynamicTaxonomyNode(
      id: ((json['id'] ?? 0) as num).toInt(),
      parentId: (json['parentId'] as num?)?.toInt(),
      name: (json['name'] ?? '').toString(),
      fullPath: (json['fullPath'] ?? json['name'] ?? '').toString(),
      scope: (json['scope'] ?? 'BOTH').toString(),
      thumbnailUrl: json['thumbnailUrl']?.toString(),
      accentColor: json['accentColor']?.toString(),
      itemCount: ((json['itemCount'] ?? 0) as num).toInt(),
      children: rawChildren.whereType<Map>().map((c) => DynamicTaxonomyNode.fromJson(Map<String, dynamic>.from(c))).toList(),
    );
  }

  static List<DynamicTaxonomyNode> fromApiTree(List<dynamic> rawTree) {
    return rawTree.whereType<Map>().map((n) => DynamicTaxonomyNode.fromJson(Map<String, dynamic>.from(n))).toList();
  }

  static List<DynamicTaxonomyNode> fallbackTree() {
    int synthId = 1;
    return kExamTaxonomy.map((tab) {
      final tId = synthId++;
      return DynamicTaxonomyNode(
        id: tId,
        name: tab.title,
        fullPath: tab.title,
        children: tab.folders.map((l1) {
          final l1Id = synthId++;
          final l1Path = '${tab.title} > ${l1.title}';
          return DynamicTaxonomyNode(
            id: l1Id,
            parentId: tId,
            name: l1.title,
            fullPath: l1Path,
            children: l1.subFolders.map((l2) {
              final l2Id = synthId++;
              final l2Path = '$l1Path > ${l2.title}';
              return DynamicTaxonomyNode(
                id: l2Id,
                parentId: l1Id,
                name: l2.title,
                fullPath: l2Path,
                children: l2.stages.map((st) {
                  return DynamicTaxonomyNode(
                    id: synthId++,
                    parentId: l2Id,
                    name: st,
                    fullPath: '$l2Path > $st',
                  );
                }).toList(),
              );
            }).toList(),
          );
        }).toList(),
      );
    }).toList();
  }
}

class DynamicTaxonomySearchHit {
  final int rootIndex;
  final List<DynamicTaxonomyNode> drillPath;
  final String breadcrumb;
  final String label;

  const DynamicTaxonomySearchHit({
    required this.rootIndex,
    required this.drillPath,
    required this.breadcrumb,
    required this.label,
  });
}

List<DynamicTaxonomySearchHit> searchDynamicTaxonomy(List<DynamicTaxonomyNode> roots, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final hits = <DynamicTaxonomySearchHit>[];

  void walk(int rootIdx, DynamicTaxonomyNode node, List<DynamicTaxonomyNode> ancestors) {
    final path = [...ancestors, node];
    if (ancestors.isNotEmpty && node.name.toLowerCase().contains(q)) {
      hits.add(DynamicTaxonomySearchHit(
        rootIndex: rootIdx,
        drillPath: path.sublist(1),
        breadcrumb: ancestors.map((a) => a.name).join(' > '),
        label: node.name,
      ));
    }
    for (final ch in node.children) {
      walk(rootIdx, ch, path);
    }
  }

  for (int i = 0; i < roots.length; i++) {
    walk(i, roots[i], const []);
  }
  return hits;
}

bool itemMatchesDynamicPath(Map<String, dynamic> item, DynamicTaxonomyNode root, List<DynamicTaxonomyNode> drillPath) {
  if (drillPath.isEmpty) {
    return itemMatchesTaxonomySelection(item, tabTitle: root.name);
  }
  final selectedNode = drillPath.last;
  final tax = (item['taxonomyPath'] ?? '').toString().trim().toLowerCase();
  final targetFull = selectedNode.fullPath.trim().toLowerCase();
  if (tax.isNotEmpty) {
    if (tax == targetFull || tax.startsWith('$targetFull > ')) return true;
    final allTokens = [root.name, ...drillPath.map((n) => n.name)].map((e) => e.toLowerCase()).toList();
    if (allTokens.every((tok) => tax.contains(tok))) return true;
  }
  return itemMatchesTaxonomySelection(
    item,
    tabTitle: root.name,
    l1Title: drillPath.isNotEmpty ? drillPath[0].name : null,
    l2Title: drillPath.length >= 2 ? drillPath[1].name : null,
    stageTitle: drillPath.length >= 3 ? drillPath[2].name : null,
  );
}

String normalizeTestTypeCode(String? raw) {
  final s = (raw ?? 'MOCK_TEST').trim().toUpperCase().replaceAll(' ', '_').replaceAll('-', '_');
  if (s == 'SUBJECT_WISE_TEST' || s == 'CHAPTER_WISE' || s == 'SUBJECT_WISE' || s == 'CHAPTER_WISE_TEST') {
    return 'SUBJECT_WISE_TEST';
  }
  if (s == 'PYQ_TEST' || s == 'PYQ' || s == 'PREVIOUS_YEAR' || s == 'PREVIOUS_YEAR_PYQ') {
    return 'PYQ_TEST';
  }
  return 'MOCK_TEST';
}

String formatTestTypeLabel(String? raw) {
  switch (normalizeTestTypeCode(raw)) {
    case 'SUBJECT_WISE_TEST':
      return 'SUBJECT WISE TEST';
    case 'PYQ_TEST':
      return 'PYQ TEST';
    default:
      return 'MOCK TEST';
  }
}

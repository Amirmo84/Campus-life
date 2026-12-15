import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../domain/search.dart';
import '../../../providers.dart';
import '../../navigation.dart';
import '../../widgets/common.dart';

/// Global search (design SCR_10): one box over the current semester's
/// courses, assignments, projects, exams and classes, plus events.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _query = TextEditingController();
  SearchKind? _kind; // null = all

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final src = SearchSource(
      courses: ref.watch(coursesProvider).value ?? const [],
      sessions: ref.watch(sessionsProvider).value ?? const [],
      assignments: ref.watch(assignmentsProvider).value ?? const [],
      projects: ref.watch(projectsProvider).value ?? const [],
      phases: ref.watch(phasesProvider).value ?? const [],
      exams: ref.watch(examsProvider).value ?? const [],
      events: ref.watch(eventsProvider).value ?? const [],
    );
    final results = search(_query.text, src, s);
    final counts = <SearchKind, int>{};
    for (final r in results) {
      counts[r.kind] = (counts[r.kind] ?? 0) + 1;
    }
    // A filter whose kind has no results anymore falls back to "all".
    final kind = counts.containsKey(_kind) ? _kind : null;
    final shown = kind == null
        ? results
        : results.where((r) => r.kind == kind).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(s.searchTitle),
            Text(
              s.searchSubtitle,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _query,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: s.searchHint,
                prefixIcon: const Icon(CupertinoIcons.search),
                suffixIcon: _query.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(_query.clear),
                      ),
              ),
            ),
          ),
          if (results.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _chip(s.all, results.length, kind == null, null),
                  for (final k in SearchKind.values)
                    if (counts[k] != null)
                      _chip(kindPlural(s, k), counts[k]!, kind == k, k),
                ],
              ),
            ),
          Expanded(
            child: _query.text.trim().isEmpty
                ? _Hint(s.searchEmptyHint, CupertinoIcons.search)
                : shown.isEmpty
                ? _Hint(s.noResults, CupertinoIcons.search)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    itemCount: shown.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: Space.s8),
                    itemBuilder: (_, i) => _ResultCard(result: shown[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, int count, bool selected, SearchKind? kind) {
    final fa = S.of(context).isFa;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: Space.s8),
      child: ChoiceChip(
        label: Text('$label (${Dates.digits(count, fa)})'),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _kind = kind),
      ),
    );
  }
}

String kindLabel(S s, SearchKind k) => switch (k) {
  SearchKind.course => s.kindCourse,
  SearchKind.assignment => s.kindAssignment,
  SearchKind.project => s.kindProject,
  SearchKind.exam => s.kindExam,
  SearchKind.classSession => s.kindClass,
  SearchKind.event => s.kindEvent,
};

String kindPlural(S s, SearchKind k) => switch (k) {
  SearchKind.course => s.courses,
  SearchKind.assignment => s.tabAssignments,
  SearchKind.project => s.tabProjects,
  SearchKind.exam => s.tabExams,
  SearchKind.classSession => s.classesPlural,
  SearchKind.event => s.events,
};

/// Badge colors from the design: assignment blue, project purple, class teal.
Color kindColor(BuildContext context, SearchKind k) {
  final scheme = Theme.of(context).colorScheme;
  final colors = context.appColors;
  return switch (k) {
    SearchKind.assignment => scheme.primary,
    SearchKind.project => scheme.tertiary,
    SearchKind.classSession => scheme.secondary,
    SearchKind.exam => colors.warning,
    SearchKind.event => colors.success,
    SearchKind.course => scheme.onSurfaceVariant,
  };
}

class _ResultCard extends ConsumerWidget {
  const _ResultCard({required this.result});
  final SearchResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final color = kindColor(context, result.kind);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openReminderTarget(
          result.target.encode(),
          ref.read(databaseProvider),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Space.s12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (result.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        Dates.digits(result.subtitle, s.isFa),
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: Space.s8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                child: Text(
                  kindLabel(s, result.kind),
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text, this.icon);
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Space.s16),
    child: Align(
      alignment: Alignment.topCenter,
      child: EmptyHint(text, icon: icon),
    ),
  );
}

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../data/database.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';
import 'event_form_sheet.dart';

/// All events: upcoming first (soonest on top), then past ones.
class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final events = ref.watch(eventsProvider).value ?? const [];
    final now = DateTime.now();
    final upcoming = events.where((e) => !e.eventDate.isBefore(now)).toList();
    final past = events.where((e) => e.eventDate.isBefore(now)).toList()
      ..sort((a, b) => b.eventDate.compareTo(a.eventDate));

    return Scaffold(
      appBar: AppBar(title: Text(s.events)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-event-list',
        onPressed: () => showFormSheet(context, const EventFormSheet()),
        icon: const Icon(CupertinoIcons.add),
        label: Text(s.addEvent),
      ),
      body: events.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: EmptyHint(s.noEvents, icon: CupertinoIcons.sparkles),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(Space.s16, 0, Space.s16, 96),
              children: [
                if (upcoming.isNotEmpty) ...[
                  SectionHeader(s.upcoming),
                  for (final e in upcoming) EventTile(event: e),
                ],
                if (past.isNotEmpty) ...[
                  SectionHeader(s.pastEvents),
                  for (final e in past)
                    Opacity(opacity: 0.6, child: EventTile(event: e)),
                ],
              ],
            ),
    );
  }
}

class EventTile extends ConsumerWidget {
  const EventTile({super.key, required this.event});
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final poster = ref.watch(eventPosterProvider(event.id)).value;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: AccentCard(
        accent: scheme.primary,
        onTap: () => showFormSheet(context, EventFormSheet(initial: event)),
        child: Row(
          children: [
            if (poster != null)
              PosterImage(poster, width: 56, height: 56)
            else
              CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
                child: Icon(eventCategories[event.category] ?? CupertinoIcons.calendar),
              ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${Dates.dayMonthTime(event.eventDate, fa)} • '
                    '${event.location}',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  Text(
                    [
                      s.eventCategory(event.category),
                      if (event.organizer != null) event.organizer!,
                    ].join(' • '),
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  if (event.description != null)
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s4),
                      child: Text(
                        event.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
            if (event.hasReminder)
              Icon(
                CupertinoIcons.bell,
                size: 20,
                color: scheme.primary,
              ),
          ],
        ),
      ),
    );
  }
}

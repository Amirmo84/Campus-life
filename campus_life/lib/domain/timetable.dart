/// Pure timetable rules: time parsing and clash detection.
///
/// Times are stored as zero-padded "HH:mm" strings (`timetable_sessions`),
/// so they also sort correctly as text.
library;

/// A session reduced to what clash detection needs.
typedef Slot = ({int id, int day, String start, String end});

/// "08:30" → 510 (minutes since midnight).
int toMinutes(String hhmm) {
  final parts = hhmm.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// 510 → "08:30" (zero-padded, as stored in the database).
String fromMinutes(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Two sessions clash when they are on the same day and their time ranges
/// overlap. Back-to-back sessions (one ends 10:00, next starts 10:00) do not.
bool overlaps(Slot a, Slot b) =>
    a.day == b.day &&
    toMinutes(a.start) < toMinutes(b.end) &&
    toMinutes(b.start) < toMinutes(a.end);

/// Sessions in [others] that clash with [slot] (ignoring [slot] itself).
List<Slot> clashesWith(Slot slot, Iterable<Slot> others) => [
  for (final o in others)
    if (o.id != slot.id && overlaps(slot, o)) o,
];

/// IDs of every session that clashes with at least one other session.
Set<int> clashingIds(List<Slot> slots) {
  final ids = <int>{};
  for (var i = 0; i < slots.length; i++) {
    for (var j = i + 1; j < slots.length; j++) {
      if (overlaps(slots[i], slots[j])) {
        ids
          ..add(slots[i].id)
          ..add(slots[j].id);
      }
    }
  }
  return ids;
}

/// Whether [now] (minutes since midnight) falls inside the session.
bool isOngoing(Slot slot, int now) =>
    toMinutes(slot.start) <= now && now < toMinutes(slot.end);

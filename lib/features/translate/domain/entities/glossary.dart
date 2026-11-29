/// A name or term of a comic and how it is written in the translation
/// (`ティルミナ` → `Tilmina`), so it stays the same from page to page and
/// chapter to chapter.
class GlossaryEntry {
  const GlossaryEntry({
    required this.source,
    required this.target,
    this.note = '',
    this.locked = false,
  });

  factory GlossaryEntry.fromJson(Map<String, dynamic> json) => GlossaryEntry(
    source: json['s'] as String,
    target: json['t'] as String,
    note: json['n'] as String? ?? '',
    locked: json['l'] == true,
  );

  /// As written in the comic.
  final String source;

  /// As written in the translation.
  final String target;

  /// A short hint for the model (who it is, how they speak); not part of
  /// the translation.
  final String note;

  /// Set or changed by the reader: the model never replaces it.
  final bool locked;

  Map<String, dynamic> toJson() => {
    's': source,
    't': target,
    if (note.isNotEmpty) 'n': note,
    if (locked) 'l': true,
  };

  GlossaryEntry copyWith({
    String? source,
    String? target,
    String? note,
    bool? locked,
  }) => GlossaryEntry(
    source: source ?? this.source,
    target: target ?? this.target,
    note: note ?? this.note,
    locked: locked ?? this.locked,
  );

  @override
  bool operator ==(Object other) =>
      other is GlossaryEntry &&
      other.source == source &&
      other.target == target &&
      other.note == note &&
      other.locked == locked;

  @override
  int get hashCode => Object.hash(source, target, note, locked);

  @override
  String toString() => 'GlossaryEntry($source → $target)';
}

/// Entries sent with a request at most: the ones its texts use.
const maxGlossaryEntries = 40;

/// [known] with the entries of [found] whose source it has not got yet
/// (blank ones left out): a term keeps the first translation it was given,
/// so a name reads the same in every chapter.
List<GlossaryEntry> mergeGlossary(
  List<GlossaryEntry> known,
  Iterable<GlossaryEntry> found,
) {
  final seen = {for (final e in known) _norm(e.source)};
  return [
    ...known,
    for (final e in found)
      if (e.source.trim().isNotEmpty &&
          e.target.trim().isNotEmpty &&
          seen.add(_norm(e.source)))
        GlossaryEntry(
          source: e.source.trim(),
          target: e.target.trim(),
          note: e.note.trim(),
        ),
  ];
}

/// The entries of [glossary] that [texts] use (their source in one of
/// them, ignoring case and spaces), at most [maxGlossaryEntries], so a
/// request carries only the terms it needs.
List<GlossaryEntry> glossaryFor(
  List<GlossaryEntry> glossary,
  Iterable<String> texts,
) {
  if (glossary.isEmpty) return const [];
  final all = _norm(texts.join('\n'));
  return [
    for (final e in glossary)
      if (_norm(e.source).isNotEmpty && all.contains(_norm(e.source))) e,
  ].take(maxGlossaryEntries).toList();
}

String _norm(String text) => text.toLowerCase().replaceAll(RegExp(r'\s+'), '');

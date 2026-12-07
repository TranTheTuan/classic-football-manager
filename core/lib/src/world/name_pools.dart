class Culture {
  final List<String> first, last;
  const Culture(this.first, this.last);
}

/// Fictional name pools (parsed from data/names.json by the caller).
class NamePools {
  final List<Culture> cultures;
  final List<String> places, suffixes;
  const NamePools(this.cultures, this.places, this.suffixes);

  factory NamePools.fromJson(Map<String, dynamic> j) => NamePools(
        [
          for (final c in j['cultures'] as List)
            Culture((c['first'] as List).cast<String>(), (c['last'] as List).cast<String>())
        ],
        (j['places'] as List).cast<String>(),
        (j['suffixes'] as List).cast<String>(),
      );
}

/// The user club's identity. Kit and crest fields are store item indexes; the app owns the
/// pictures. The club name lives in `Club.name`.
class ClubProfile {
  final String fanClub, city, country;
  final int homeShirt, awayShirt, homeGk, awayGk, crest;
  const ClubProfile(
      {this.fanClub = '', this.city = '', this.country = '', this.homeShirt = 0, this.awayShirt = 1,
      this.homeGk = 0, this.awayGk = 1, this.crest = 0});

  ClubProfile copyWith(
          {String? fanClub, String? city, String? country, int? homeShirt, int? awayShirt, int? homeGk,
          int? awayGk, int? crest}) =>
      ClubProfile(
          fanClub: fanClub ?? this.fanClub,
          city: city ?? this.city,
          country: country ?? this.country,
          homeShirt: homeShirt ?? this.homeShirt,
          awayShirt: awayShirt ?? this.awayShirt,
          homeGk: homeGk ?? this.homeGk,
          awayGk: awayGk ?? this.awayGk,
          crest: crest ?? this.crest);

  Map<String, dynamic> toJson() => {
        'fanClub': fanClub, 'city': city, 'country': country, 'homeShirt': homeShirt,
        'awayShirt': awayShirt, 'homeGk': homeGk, 'awayGk': awayGk, 'crest': crest,
      };
  factory ClubProfile.fromJson(Map<String, dynamic> j) => ClubProfile(
      fanClub: j['fanClub'] as String,
      city: j['city'] as String,
      country: j['country'] as String,
      homeShirt: j['homeShirt'] as int,
      awayShirt: j['awayShirt'] as int,
      homeGk: j['homeGk'] as int,
      awayGk: j['awayGk'] as int,
      crest: j['crest'] as int);

  @override
  bool operator ==(Object other) =>
      other is ClubProfile && fanClub == other.fanClub && city == other.city && country == other.country &&
      homeShirt == other.homeShirt && awayShirt == other.awayShirt && homeGk == other.homeGk && awayGk == other.awayGk &&
      crest == other.crest;
  @override
  int get hashCode => Object.hash(fanClub, city, country, homeShirt, awayShirt, homeGk, awayGk, crest);
}

class CoachProfile {
  final String name, country;
  const CoachProfile({this.name = '', this.country = ''});

  CoachProfile copyWith({String? name, String? country}) =>
      CoachProfile(name: name ?? this.name, country: country ?? this.country);

  Map<String, dynamic> toJson() => {'name': name, 'country': country};
  factory CoachProfile.fromJson(Map<String, dynamic> j) =>
      CoachProfile(name: j['name'] as String, country: j['country'] as String);

  @override
  bool operator ==(Object other) => other is CoachProfile && name == other.name && country == other.country;
  @override
  int get hashCode => Object.hash(name, country);
}

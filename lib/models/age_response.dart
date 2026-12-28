enum AgeResponse {
  under18('Under 18'),
  age18to24('18–24'),
  age25to34('25–34'),
  age35to44('35–44'),
  age45to54('45–54'),
  age55plus('55+'),
  declined('Prefer not to say'),
  dismissed('Skipped'),
  removed('Not shared');

  const AgeResponse(this.label);
  final String label;

  bool get isBand => index <= age55plus.index;
  bool get adult => isBand && this != under18;
}

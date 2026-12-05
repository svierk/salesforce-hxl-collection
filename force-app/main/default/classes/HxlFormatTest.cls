@IsTest
private class HxlFormatTest {
  @IsTest
  static void initialsOfUpToTwoWords() {
    // given / when / then
    Assert.areEqual('NT', HxlFormat.initials('Northwind Traders'), 'two words');
    Assert.areEqual('WW', HxlFormat.initials('Wide World Importers'), 'at most two');
    Assert.areEqual('A', HxlFormat.initials('  acme  '), 'one word, trimmed, upper case');
    Assert.areEqual('NT', HxlFormat.initials('Northwind & Traders'), 'symbols are skipped');
    Assert.areEqual('', HxlFormat.initials(null), 'null');
    Assert.areEqual('', HxlFormat.initials('   '), 'blank');
  }

  @IsTest
  static void numbersInTheUsersLocale() {
    // given
    Decimal value = 1234567.5;

    // when / then
    Assert.areEqual(value.format(), HxlFormat.num(value), 'number');
    Assert.areEqual('', HxlFormat.num(null), 'null');
  }

  @IsTest
  static void moneyIsShortened() {
    // given
    String currencyCode = UserInfo.getDefaultCurrency() + ' ';

    // when / then
    Assert.areEqual(currencyCode + (1.5).format() + 'B', HxlFormat.money(1500000000), 'billions');
    Assert.areEqual(currencyCode + (48.2).format() + 'M', HxlFormat.money(48200000), 'millions');
    Assert.areEqual(currencyCode + (42.5).format() + 'K', HxlFormat.money(42500), 'thousands');
    Assert.areEqual(currencyCode + '999', HxlFormat.money(999), 'below a thousand');
    Assert.areEqual(currencyCode + (-2.4).format() + 'M', HxlFormat.money(-2400000), 'negative');
    Assert.areEqual('', HxlFormat.money(null), 'null');
  }

  @IsTest
  static void datesInTheUsersLocale() {
    // given
    Date day = Date.newInstance(2026, 12, 24);

    // when / then
    Assert.areEqual(day.format(), HxlFormat.day(day), 'date');
    Assert.areEqual('', HxlFormat.day(null), 'null');
  }
}

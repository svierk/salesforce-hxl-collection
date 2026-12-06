@IsTest
private class HxlSampleAccountCardTest {
  @TestSetup
  static void setup() {
    HxlSampleTestData.create();
  }

  private static HxlView.Card call(String account) {
    HxlSampleAccountCard.Request request = new HxlSampleAccountCard.Request();
    request.account = account;
    return HxlSampleAccountCard.getAccountCard(new List<HxlSampleAccountCard.Request>{ request })[0].view;
  }

  private static String field(HxlView.Card view, String label) {
    for (HxlView.Field field : view.fields) {
      if (field.label == label) {
        return field.value;
      }
    }
    return null;
  }

  @IsTest
  static void showsTheAccountWithItsOpenPipeline() {
    // given / when
    Test.startTest();
    HxlView.Card view = call(HxlSampleTestData.RETAIL_BIG);
    Test.stopTest();

    // then
    Assert.areEqual(HxlSampleTestData.RETAIL_BIG, view.title, 'title');
    Assert.areEqual('ZR', view.initials, 'initials');
    Assert.areEqual('Customer - Direct', view.badge, 'type as badge');
    Assert.areEqual('Seattle, USA', view.subtitle, 'place');
    Assert.areEqual('Retail', field(view, 'Industry'), 'industry');
    Assert.areEqual(HxlFormat.money(5000000), field(view, 'Annual revenue'), 'revenue');
    Assert.areEqual(UserInfo.getName(), field(view, 'Owner'), 'owner');
    Assert.areEqual('2 · ' + HxlFormat.money(40000), field(view, 'Open opportunities'), 'pipeline');
    Assert.areEqual(HxlFormat.day(Date.today().addDays(5)), field(view, 'Next close date'), 'next close');
    Assert.areEqual(2, view.actions.size(), 'two actions');
    Assert.isTrue(view.actions[0].isPrimary && view.actions[0].isMessage, 'follow-up question');
    Assert.isTrue(view.actions[1].isLink && view.actions[1].url.contains('/lightning/r/'), 'record link');
  }

  @IsTest
  static void exactNameWinsOverPartialMatches() {
    // given / when
    Test.startTest();
    HxlView.Card view = call('zephyrine retail small');
    Test.stopTest();

    // then
    Assert.areEqual(HxlSampleTestData.RETAIL_SMALL, view.title, 'exact match');
    Assert.areEqual('None', field(view, 'Open opportunities'), 'no pipeline');
    Assert.areEqual('—', field(view, 'Next close date'), 'no close date');
    Assert.isFalse(view.hasBadge || view.hasSubtitle, 'no type, no place');
    Assert.areEqual(1, view.actions.size(), 'only the record link without pipeline');
  }

  @IsTest
  static void partialNameFindsTheFirstMatch() {
    // given / when
    Test.startTest();
    HxlView.Card view = call('Bank');
    Test.stopTest();

    // then
    Assert.areEqual(HxlSampleTestData.BANK, view.title, 'partial match');
  }

  @IsTest
  static void unknownAndMissingNames() {
    // given / when
    Test.startTest();
    HxlView.Card unknown = call('Nobody Inc');
    HxlView.Card missing = call('  ');
    Test.stopTest();

    // then
    Assert.isTrue(unknown.hasMessage && !unknown.isError && !unknown.hasFields, 'unknown name');
    Assert.isTrue(missing.isError, 'missing name');
  }

  @IsTest
  static void userWithoutAccessGetsAnErrorView() {
    // given
    User restricted = HxlSampleTestData.restrictedUser();
    HxlView.Card view;

    // when
    Test.startTest();
    System.runAs(restricted) {
      view = call(HxlSampleTestData.BANK);
    }
    Test.stopTest();

    // then
    Assert.isTrue(view.isError, 'error view');
    Assert.isFalse(view.hasFields, 'no fields leak');
  }
}

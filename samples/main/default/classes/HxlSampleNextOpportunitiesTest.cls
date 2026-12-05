@IsTest
private class HxlSampleNextOpportunitiesTest {
  @TestSetup
  static void setup() {
    HxlSampleTestData.create();
  }

  private static HxlView.ItemList call(String account) {
    HxlSampleNextOpportunities.Request request = new HxlSampleNextOpportunities.Request();
    request.account = account;
    return HxlSampleNextOpportunities.getNextOpportunities(new List<HxlSampleNextOpportunities.Request>{ request })[0]
      .view;
  }

  @IsTest
  static void listsOpenOpportunitiesByCloseDate() {
    // given / when
    Test.startTest();
    HxlView.ItemList view = call('');
    Test.stopTest();

    // then
    Assert.isFalse(view.isRanked, 'plain list');
    Assert.areEqual('All accounts', view.badge, 'badge');
    Assert.areEqual(3, view.items.size(), 'open only');
    Assert.areEqual('Big Renewal', view.items[0].title, 'closes first');
    Assert.areEqual('Prospecting', view.items[0].badge, 'stage');
    Assert.areEqual(HxlFormat.money(10000), view.items[0].value, 'amount');
    Assert.isTrue(
      view.items[0].subtitle.startsWith(HxlSampleTestData.RETAIL_BIG + ' · closes '),
      view.items[0].subtitle
    );
  }

  @IsTest
  static void filtersByPartOfTheAccountName() {
    // given / when
    Test.startTest();
    HxlView.ItemList view = call('zephyrine bank');
    Test.stopTest();

    // then
    Assert.areEqual(1, view.items.size(), 'one account');
    Assert.areEqual('Bank Renewal', view.items[0].title, 'its opportunity');
  }

  @IsTest
  static void wildcardsInTheNameAreEscaped() {
    // given / when
    Test.startTest();
    HxlView.ItemList view = call('%');
    Test.stopTest();

    // then
    Assert.isFalse(view.hasItems, 'a percent sign matches only itself');
    Assert.isTrue(view.hasMessage, 'empty message');
  }

  @IsTest
  static void userWithoutAccessGetsAnErrorView() {
    // given
    User restricted = HxlSampleTestData.restrictedUser();
    HxlView.ItemList view;

    // when
    Test.startTest();
    System.runAs(restricted) {
      view = call(null);
    }
    Test.stopTest();

    // then
    Assert.isTrue(view.isError, 'error view');
    Assert.isFalse(view.hasItems, 'no items leak');
  }
}

@IsTest
private class HxlSampleTopAccountsTest {
  @TestSetup
  static void setup() {
    HxlSampleTestData.create();
  }

  private static HxlView.ItemList call(String industry) {
    HxlSampleTopAccounts.Request request = new HxlSampleTopAccounts.Request();
    request.industry = industry;
    return HxlSampleTopAccounts.getTopAccounts(new List<HxlSampleTopAccounts.Request>{ request })[0].view;
  }

  @IsTest
  static void ranksAllAccountsByRevenue() {
    // given / when
    Test.startTest();
    HxlView.ItemList view = call(null);
    Test.stopTest();

    // then
    Assert.isTrue(view.isRanked && view.hasItems, 'ranked list');
    Assert.areEqual('All industries', view.badge, 'badge');
    Assert.areEqual(3, view.items.size(), 'items');
    Assert.areEqual(HxlSampleTestData.BANK, view.items[0].title, 'biggest first');
    Assert.areEqual('1', view.items[0].rank, 'rank');
    Assert.areEqual(HxlFormat.money(70000000), view.items[0].value, 'revenue');
    Assert.areEqual('Banking · Frankfurt', view.items[0].subtitle, 'industry and city');
    Assert.areEqual('Retail', view.items[2].subtitle, 'industry without a city');
    Assert.isTrue(view.actions[0].isPrimary && view.actions[0].isMessage, 'follow-up question');
  }

  @IsTest
  static void filtersByIndustry() {
    // given / when
    Test.startTest();
    HxlView.ItemList view = call(' Retail ');
    Test.stopTest();

    // then
    Assert.areEqual('Retail', view.badge, 'badge');
    Assert.areEqual(2, view.items.size(), 'retail only');
    Assert.areEqual(HxlSampleTestData.RETAIL_BIG, view.items[0].title, 'biggest retail first');
  }

  @IsTest
  static void unknownIndustryGivesTheEmptyMessage() {
    // given / when
    Test.startTest();
    HxlView.ItemList view = call('Shipbuilding');
    Test.stopTest();

    // then
    Assert.isFalse(view.hasItems, 'no items');
    Assert.isTrue(view.hasMessage && !view.isError, 'empty message');
    Assert.isTrue(view.message.contains('Shipbuilding'), view.message);
  }

  @IsTest
  static void answersEveryRequestOfABundledCall() {
    // given
    HxlSampleTopAccounts.Request retail = new HxlSampleTopAccounts.Request();
    retail.industry = 'Retail';

    // when
    Test.startTest();
    List<HxlView.ItemListResult> results = HxlSampleTopAccounts.getTopAccounts(
      new List<HxlSampleTopAccounts.Request>{ retail, new HxlSampleTopAccounts.Request() }
    );
    Test.stopTest();

    // then
    Assert.areEqual(2, results.size(), 'one result per request');
    Assert.areEqual(2, results[0].view.items.size(), 'retail');
    Assert.areEqual(3, results[1].view.items.size(), 'all');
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

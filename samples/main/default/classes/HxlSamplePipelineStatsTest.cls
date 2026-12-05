@IsTest
private class HxlSamplePipelineStatsTest {
  @TestSetup
  static void setup() {
    HxlSampleTestData.create();
  }

  private static HxlView.Stats call(String industry) {
    HxlSamplePipelineStats.Request request = new HxlSamplePipelineStats.Request();
    request.industry = industry;
    return HxlSamplePipelineStats.getPipelineStats(new List<HxlSamplePipelineStats.Request>{ request })[0].view;
  }

  @IsTest
  static void figuresOfTheWholePipeline() {
    // given / when
    Test.startTest();
    HxlView.Stats view = call(null);
    Test.stopTest();

    // then
    Assert.areEqual(4, view.stats.size(), 'four figures');
    Assert.isTrue(view.caption.startsWith('All industries · '), view.caption);
    HxlView.Stat open = view.stats[0];
    Assert.areEqual(HxlFormat.money(90000), open.value, 'open pipeline');
    Assert.areEqual('3 deals', open.trend, 'open deals');
    Assert.isTrue(open.isNeutral, 'count is neutral');
    HxlView.Stat soon = view.stats[1];
    Assert.areEqual(HxlFormat.money(60000), soon.value, 'closing soon');
    Assert.areEqual('2 deals', soon.trend, 'deals closing soon');
    HxlView.Stat won = view.stats[2];
    Assert.areEqual(HxlFormat.money(120000), won.value, 'won this year');
    Assert.areEqual('+' + HxlFormat.num(20) + ' % vs. last year', won.trend, 'won change');
    Assert.isTrue(won.isPositive, 'more won is good news');
    HxlView.Stat rate = view.stats[3];
    Assert.areEqual(HxlFormat.num(67) + ' %', rate.value, '2 of 3 closed deals won');
    Assert.areEqual('+' + HxlFormat.num(17) + ' pts vs. last year', rate.trend, 'against 1 of 2');
    Assert.isTrue(view.actions[0].isPrimary, 'follow-up question');
  }

  @IsTest
  static void figuresOfOneIndustryWithBadNews() {
    // given / when
    Test.startTest();
    HxlView.Stats view = call('Retail');
    Test.stopTest();

    // then
    Assert.isTrue(view.caption.startsWith('Retail · '), view.caption);
    Assert.areEqual(HxlFormat.money(40000), view.stats[0].value, 'retail pipeline');
    Assert.areEqual('1 deal', view.stats[1].trend, 'singular');
    Assert.areEqual('-' + HxlFormat.num(40) + ' % vs. last year', view.stats[2].trend.replace('--', '-'), 'won change');
    Assert.isTrue(view.stats[2].isNegative, 'less won is bad news');
    Assert.areEqual(HxlFormat.num(100) + ' %', view.stats[3].value, '1 of 1 won');
    Assert.isTrue(view.stats[3].isPositive, 'better win rate');
  }

  @IsTest
  static void unknownIndustryGivesTheEmptyMessage() {
    // given / when
    Test.startTest();
    HxlView.Stats view = call('Shipbuilding');
    Test.stopTest();

    // then
    Assert.isFalse(view.hasStats, 'no figures');
    Assert.isTrue(view.hasMessage && !view.isError, 'empty message');
  }

  @IsTest
  static void userWithoutAccessGetsAnErrorView() {
    // given
    User restricted = HxlSampleTestData.restrictedUser();
    HxlView.Stats view;

    // when
    Test.startTest();
    System.runAs(restricted) {
      view = call(null);
    }
    Test.stopTest();

    // then
    Assert.isTrue(view.isError, 'error view');
    Assert.isFalse(view.hasStats, 'no figures leak');
  }
}

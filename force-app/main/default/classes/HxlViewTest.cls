@IsTest
private class HxlViewTest {
  @IsTest
  static void itemListStartsEmptyWithoutNulls() {
    // given / when
    HxlView.ItemListResult result = new HxlView.ItemListResult();

    // then
    HxlView.ItemList view = result.view;
    Assert.areEqual('', view.title, 'title');
    Assert.areEqual('', view.subtitle, 'subtitle');
    Assert.areEqual('', view.badge, 'badge');
    Assert.areEqual('', view.message, 'message');
    Assert.isFalse(view.hasItems, 'hasItems');
    Assert.isFalse(view.hasActions, 'hasActions');
    Assert.isFalse(view.hasMessage, 'hasMessage');
    Assert.isFalse(view.isRanked, 'isRanked');
    Assert.areEqual(0, view.items.size(), 'items');
    Assert.areEqual(0, view.actions.size(), 'actions');
  }

  @IsTest
  static void rankingNumbersItemsUnlessTheyBringARank() {
    // given
    HxlView.ItemList view = new HxlView.ItemList('Top').asRanking();
    HxlView.Item own = new HxlView.Item('Own rank');
    own.rank = 'T1';

    // when
    view.add(new HxlView.Item('First')).add(own).add(new HxlView.Item('Third'));

    // then
    Assert.isTrue(view.isRanked, 'isRanked');
    Assert.isTrue(view.hasItems, 'hasItems');
    Assert.areEqual('1', view.items[0].rank, 'first rank');
    Assert.areEqual('T1', view.items[1].rank, 'own rank kept');
    Assert.areEqual('3', view.items[2].rank, 'third rank');
  }

  @IsTest
  static void defaultItemHasNoNulls() {
    // given / when
    HxlView.Item item = new HxlView.Item();

    // then
    Assert.areEqual('', item.title + item.rank + item.subtitle + item.value + item.badge + item.initials, 'no nulls');
    Assert.isFalse(item.hasSubtitle || item.hasValue || item.hasBadge, 'no flags');
  }

  @IsTest
  static void plainListLeavesRanksEmpty() {
    // given / when
    HxlView.ItemList view = new HxlView.ItemListResult(new HxlView.ItemList('Plain').add(new HxlView.Item('One'))).view;

    // then
    Assert.areEqual('Plain', view.title, 'the result carries the view');
    Assert.areEqual('', view.items[0].rank, 'rank');
  }

  @IsTest
  static void optionalTextsSetTheirFlags() {
    // given / when
    HxlView.ItemList view = new HxlView.ItemList(null).withSubtitle('Sub').withBadge('Badge');
    HxlView.ItemList blank = new HxlView.ItemList('Blank').withSubtitle(' ').withBadge(null);
    HxlView.Item item = new HxlView.Item('Edge Communications').withSubtitle('S').withValue('V').withBadge('B');
    HxlView.Item bare = new HxlView.Item(null).withSubtitle(null).withValue('').withBadge(null);

    // then
    Assert.areEqual('', view.title, 'null title becomes empty');
    Assert.isTrue(view.hasSubtitle && view.hasBadge, 'flags on');
    Assert.isFalse(blank.hasSubtitle || blank.hasBadge, 'flags off');
    Assert.areEqual('', blank.badge, 'null badge becomes empty');
    Assert.isTrue(item.hasSubtitle && item.hasValue && item.hasBadge, 'item flags on');
    Assert.areEqual('EC', item.initials, 'initials');
    Assert.isFalse(bare.hasSubtitle || bare.hasValue || bare.hasBadge, 'item flags off');
    Assert.areEqual('', bare.title + bare.subtitle + bare.value + bare.badge + bare.initials, 'no nulls');
  }

  @IsTest
  static void emptyMessageOnlyWhenThereAreNoItems() {
    // given
    HxlView.ItemList empty = new HxlView.ItemList('Empty');
    HxlView.ItemList full = new HxlView.ItemList('Full').add(new HxlView.Item('One'));

    // when
    empty.whenEmpty('Nothing here.');
    full.whenEmpty('Nothing here.');

    // then
    Assert.isTrue(empty.hasMessage, 'empty list shows the message');
    Assert.isFalse(empty.isError, 'empty is not an error');
    Assert.areEqual('Nothing here.', empty.message, 'message');
    Assert.isFalse(full.hasMessage, 'full list shows no message');
  }

  @IsTest
  static void errorReplacesTheMessage() {
    // given
    HxlView.ItemList view = new HxlView.ItemList('List').whenEmpty('Nothing here.');

    // when
    view.withError('No access.');

    // then
    Assert.isTrue(view.hasMessage && view.isError, 'error flags');
    Assert.areEqual('No access.', view.message, 'message');
  }

  @IsTest
  static void actionsOfEveryKind() {
    // given
    Id recordId = Account.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() + '000000000001';

    // when
    HxlView.Action link = HxlView.openLink('Open', 'https://example.com');
    HxlView.Action message = HxlView.sendMessage('Ask', 'Show more.');
    HxlView.Action record = HxlView.openRecord('Record', recordId);
    HxlView.Action noRecord = HxlView.openRecord('None', null);

    // then
    Assert.isTrue(link.isLink && !link.isMessage, 'link kind');
    Assert.areEqual('https://example.com', link.url, 'link url');
    Assert.isTrue(message.isMessage && !message.isLink, 'message kind');
    Assert.areEqual('Show more.', message.message, 'message content');
    Assert.isTrue(record.url.endsWith('/lightning/r/' + recordId + '/view'), 'record url: ' + record.url);
    Assert.isTrue(record.url.startsWith('https://'), 'record url is absolute');
    Assert.areEqual('', noRecord.url, 'no record, no url');
    Assert.isFalse(link.isPrimary, 'not primary by default');
  }

  @IsTest
  static void atMostOnePrimaryActionPerView() {
    // given
    HxlView.ItemList itemList = new HxlView.ItemList('List');
    HxlView.Card card = new HxlView.Card('Card');
    HxlView.Stats stats = new HxlView.Stats('Stats');

    // when
    itemList.addAction(HxlView.sendMessage('A', 'a').asPrimary()).addAction(HxlView.sendMessage('B', 'b').asPrimary());
    card.addAction(HxlView.sendMessage('A', 'a').asPrimary()).addAction(HxlView.sendMessage('B', 'b'));
    stats.addAction(HxlView.sendMessage('A', 'a')).addAction(HxlView.sendMessage('B', 'b').asPrimary());

    // then
    Assert.isTrue(itemList.hasActions && card.hasActions && stats.hasActions, 'hasActions');
    Assert.isFalse(itemList.actions[0].isPrimary, 'the later primary wins');
    Assert.isTrue(itemList.actions[1].isPrimary, 'last primary');
    Assert.isTrue(card.actions[0].isPrimary && !card.actions[1].isPrimary, 'card keeps its primary');
    Assert.isTrue(!stats.actions[0].isPrimary && stats.actions[1].isPrimary, 'stats primary');
  }

  @IsTest
  static void cardWithFieldsAndAnEmptyValue() {
    // given / when
    HxlView.CardResult result = new HxlView.CardResult(
      new HxlView.Card('Northwind Traders')
        .withSubtitle('Seattle')
        .withBadge('Customer')
        .addField('Industry', 'Retail')
        .addField('Owner', null)
        .whenEmpty('Not shown.')
    );

    // then
    HxlView.Card view = result.view;
    Assert.areEqual('NT', view.initials, 'initials');
    Assert.isTrue(view.hasSubtitle && view.hasBadge && view.hasFields, 'flags');
    Assert.areEqual(2, view.fields.size(), 'fields');
    Assert.areEqual('Retail', view.fields[0].value, 'value');
    Assert.areEqual('—', view.fields[1].value, 'empty value shows a dash');
    Assert.isFalse(view.hasMessage, 'a card with fields shows no empty message');
  }

  @IsTest
  static void emptyAndFailingCards() {
    // given / when
    HxlView.Card empty = new HxlView.CardResult().view.withSubtitle(null).withBadge('').whenEmpty('No account.');
    HxlView.Card failing = new HxlView.Card('X').withError('No access.');

    // then
    Assert.isTrue(empty.hasMessage && !empty.isError, 'empty card');
    Assert.isFalse(empty.hasSubtitle || empty.hasBadge || empty.hasFields || empty.hasActions, 'no other flags');
    Assert.isTrue(failing.hasMessage && failing.isError, 'failing card');
  }

  @IsTest
  static void statsWithTrendsInEveryDirection() {
    // given / when
    HxlView.StatsResult result = new HxlView.StatsResult(
      new HxlView.Stats('Pipeline')
        .withCaption('2026')
        .add(new HxlView.Stat('Up', '10').withTrend('+5 %', 1))
        .add(new HxlView.Stat('Down', '8').withTrend('-3 %', -1))
        .add(new HxlView.Stat('Flat', '7').withTrend('3 deals', 0))
        .add(new HxlView.Stat('Unknown', '6').withTrend('n/a', null))
        .add(new HxlView.Stat('Empty', null).withTrend('', 1))
    );

    // then
    List<HxlView.Stat> stats = result.view.stats;
    Assert.isTrue(result.view.hasStats && result.view.hasCaption, 'view flags');
    Assert.isTrue(stats[0].isPositive && !stats[0].isNegative && !stats[0].isNeutral, 'up');
    Assert.isTrue(stats[1].isNegative && !stats[1].isPositive && !stats[1].isNeutral, 'down');
    Assert.isTrue(stats[2].isNeutral && !stats[2].isPositive && !stats[2].isNegative, 'flat');
    Assert.isTrue(stats[3].isNeutral, 'null direction is neutral');
    Assert.areEqual('—', stats[4].value, 'empty value shows a dash');
    Assert.isFalse(stats[4].hasTrend || stats[4].isPositive || stats[4].isNeutral, 'no trend, no colour');
  }

  @IsTest
  static void emptyAndFailingStats() {
    // given / when
    HxlView.Stats empty = new HxlView.StatsResult().view.withCaption(null).whenEmpty('No figures.');
    HxlView.Stats full = new HxlView.Stats('Full').add(new HxlView.Stat()).whenEmpty('Not shown.');
    HxlView.Stats failing = new HxlView.Stats('X').withError('No access.');

    // then
    Assert.isTrue(empty.hasMessage && !empty.isError && !empty.hasCaption, 'empty stats');
    Assert.isFalse(full.hasMessage, 'full stats show no message');
    Assert.areEqual('', full.stats[0].label, 'default stat has no nulls');
    Assert.isTrue(failing.hasMessage && failing.isError, 'failing stats');
  }
}

/**
 * Sample tool of the Salesforce HXL Collection: lists the open opportunities
 * that close next. Returns the same HxlView.ItemList as HxlSampleTopAccounts,
 * so both tools share one widget, one set of Lightning types and one resource.
 */
global with sharing class HxlSampleNextOpportunities {
  private static final Integer MAX_ITEMS = 5;

  global class Request {
    @InvocableVariable(label='Account' description='Account name or part of it. Leave empty for every account.')
    global String account;
  }

  @InvocableMethod(
    label='Get Next Opportunities'
    description='Lists the open opportunities that close next, optionally for one account. Use it for questions like "What closes next?" or "Open deals of Edge Communications".'
    category='HXL Collection Samples'
  )
  global static List<HxlView.ItemListResult> getNextOpportunities(List<Request> requests) {
    List<HxlView.ItemListResult> results = new List<HxlView.ItemListResult>();
    for (Request request : requests) {
      results.add(new HxlView.ItemListResult(build(request)));
    }
    return results;
  }

  private static HxlView.ItemList build(Request request) {
    String account = String.isBlank(request?.account) ? null : request.account.trim();
    HxlView.ItemList view = new HxlView.ItemList('Closing next').withBadge(account == null ? 'All accounts' : account);

    String soql =
      'SELECT Name, Amount, CloseDate, StageName, Account.Name FROM Opportunity WHERE IsClosed = false' +
      (account == null ? '' : ' AND Account.Name LIKE :pattern') +
      ' ORDER BY CloseDate ASC LIMIT ' +
      MAX_ITEMS;
    String pattern = account == null ? null : '%' + account.replace('%', '\\%').replace('_', '\\_') + '%';
    List<Opportunity> opportunities;
    try {
      opportunities = (List<Opportunity>) Database.queryWithBinds(
        soql,
        new Map<String, Object>{ 'pattern' => pattern },
        AccessLevel.USER_MODE
      );
    } catch (QueryException e) {
      return view.withError('You do not have access to opportunities.');
    }
    for (Opportunity opportunity : opportunities) {
      view.add(
        new HxlView.Item(opportunity.Name)
          .withSubtitle(
            (opportunity.Account == null ? '' : opportunity.Account.Name + ' · ') +
              'closes ' +
              HxlFormat.day(opportunity.CloseDate)
          )
          .withValue(HxlFormat.money(opportunity.Amount))
          .withBadge(opportunity.StageName)
      );
    }
    return view
      .whenEmpty(account == null ? 'No open opportunities.' : 'No open opportunities for ' + account + '.')
      .addAction(HxlView.sendMessage('Top accounts', 'Show our top accounts by revenue.'));
  }
}

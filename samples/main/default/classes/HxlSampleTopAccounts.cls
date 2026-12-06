/**
 * Sample tool of the Salesforce HXL Collection: ranks accounts by annual
 * revenue and returns them as an HxlView.ItemList, which hxlItemListWidget
 * renders. The whole tool is this class - no widget JSON, no Lightning types.
 */
global with sharing class HxlSampleTopAccounts {
  private static final Integer MAX_ITEMS = 10;

  global class Request {
    @InvocableVariable(
      label='Industry'
      description='Industry such as Banking, Retail or Technology. Leave empty for all industries.'
    )
    global String industry;
  }

  @InvocableMethod(
    label='Get Top Accounts'
    description='Ranks accounts by annual revenue, optionally for one industry. Use it for questions like "Who are our biggest customers?" or "Top accounts in Retail".'
    category='HXL Collection Samples'
  )
  global static List<HxlView.ItemListResult> getTopAccounts(List<Request> requests) {
    List<HxlView.ItemListResult> results = new List<HxlView.ItemListResult>();
    for (Request request : requests) {
      results.add(new HxlView.ItemListResult(build(request)));
    }
    return results;
  }

  private static HxlView.ItemList build(Request request) {
    String industry = String.isBlank(request?.industry) ? null : request.industry.trim();
    HxlView.ItemList view = new HxlView.ItemList('Top accounts')
      .asRanking()
      .withBadge(industry == null ? 'All industries' : industry)
      .withSubtitle('By annual revenue');

    String soql =
      'SELECT Name, Industry, AnnualRevenue, BillingCity FROM Account WHERE AnnualRevenue != null' +
      (industry == null ? '' : ' AND Industry = :industry') +
      ' ORDER BY AnnualRevenue DESC LIMIT ' +
      MAX_ITEMS;
    List<Account> accounts;
    try {
      accounts = (List<Account>) Database.queryWithBinds(
        soql,
        new Map<String, Object>{ 'industry' => industry },
        AccessLevel.USER_MODE
      );
    } catch (QueryException e) {
      return view.withError('You do not have access to accounts.');
    }
    for (Account account : accounts) {
      view.add(
        new HxlView.Item(account.Name)
          .withSubtitle(
            String.isBlank(account.BillingCity) ? account.Industry : account.Industry + ' · ' + account.BillingCity
          )
          .withValue(HxlFormat.money(account.AnnualRevenue))
      );
    }
    return view
      .whenEmpty(
        industry == null
          ? 'No accounts with an annual revenue yet.'
          : 'No accounts with an annual revenue in ' + industry + '.'
      )
      .addAction(HxlView.sendMessage('Open opportunities', 'Show the open opportunities closing next.').asPrimary());
  }
}

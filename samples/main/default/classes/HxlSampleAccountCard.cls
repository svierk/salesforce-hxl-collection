/**
 * Sample tool of the Salesforce HXL Collection: shows one account as an
 * HxlView.Card - its key fields, its open pipeline and the next close date -
 * which hxlCardWidget renders.
 */
global with sharing class HxlSampleAccountCard {
  global class Request {
    @InvocableVariable(
      label='Account'
      description='Account name or part of it, such as Northwind or Fabrikam Banking.'
      required=true
    )
    global String account;
  }

  @InvocableMethod(
    label='Get Account Card'
    description='Shows one account with industry, type, revenue, owner and its open opportunities. Use it for questions like "Tell me about Northwind" or "Show the Fabrikam account".'
    category='HXL Collection Samples'
  )
  global static List<HxlView.CardResult> getAccountCard(List<Request> requests) {
    List<HxlView.CardResult> results = new List<HxlView.CardResult>();
    for (Request request : requests) {
      results.add(new HxlView.CardResult(build(request)));
    }
    return results;
  }

  private static HxlView.Card build(Request request) {
    String name = String.isBlank(request?.account) ? '' : request.account.trim();
    if (name == '') {
      return new HxlView.Card('Account').withError('Name an account, for example Northwind Traders.');
    }
    try {
      Account account = find(name);
      if (account == null) {
        return new HxlView.Card(name).whenEmpty('No account matches "' + name + '".');
      }
      return card(account);
    } catch (QueryException e) {
      return new HxlView.Card(name).withError('You do not have access to accounts or opportunities.');
    }
  }

  /** The account with exactly this name, else the first whose name contains it. */
  private static Account find(String name) {
    String pattern = '%' + name.replace('%', '\\%').replace('_', '\\_') + '%';
    List<Account> accounts = (List<Account>) Database.queryWithBinds(
      'SELECT Id, Name, Industry, Type, AnnualRevenue, BillingCity, BillingCountry, Owner.Name FROM Account' +
      ' WHERE Name = :name OR Name LIKE :pattern ORDER BY Name LIMIT 20',
      new Map<String, Object>{ 'name' => name, 'pattern' => pattern },
      AccessLevel.USER_MODE
    );
    for (Account account : accounts) {
      if (account.Name.equalsIgnoreCase(name)) {
        return account;
      }
    }
    return accounts.isEmpty() ? null : accounts[0];
  }

  private static HxlView.Card card(Account account) {
    List<AggregateResult> pipeline = (List<AggregateResult>) Database.queryWithBinds(
      'SELECT COUNT(Id) deals, SUM(Amount) amount, MIN(CloseDate) nextClose FROM Opportunity' +
      ' WHERE AccountId = :accountId AND IsClosed = false',
      new Map<String, Object>{ 'accountId' => account.Id },
      AccessLevel.USER_MODE
    );
    Integer deals = (Integer) pipeline[0].get('deals');
    Decimal amount = (Decimal) pipeline[0].get('amount');
    Date nextClose = (Date) pipeline[0].get('nextClose');

    List<String> place = new List<String>();
    for (String part : new List<String>{ account.BillingCity, account.BillingCountry }) {
      if (String.isNotBlank(part)) {
        place.add(part);
      }
    }
    HxlView.Card view = new HxlView.Card(account.Name)
      .withBadge(account.Type)
      .withSubtitle(String.join(place, ', '))
      .addField('Industry', account.Industry)
      .addField('Annual revenue', HxlFormat.money(account.AnnualRevenue))
      .addField('Owner', account.Owner?.Name)
      .addField('Open opportunities', deals == 0 ? 'None' : deals + ' · ' + HxlFormat.money(amount))
      .addField('Next close date', HxlFormat.day(nextClose));
    if (deals > 0) {
      view.addAction(
        HxlView.sendMessage('Open opportunities', 'Show the open opportunities of ' + account.Name + '.').asPrimary()
      );
    }
    return view.addAction(HxlView.openRecord('Open in Salesforce', account.Id));
  }
}

// Sample data for the HXL Collection samples. Safe to run again: it only
// inserts when the sample accounts are missing.
List<String> names = new List<String>{ 'Northwind Traders', 'Contoso Retail', 'Fabrikam Banking', 'Tailspin Technology', 'Wide World Importers', 'Adventure Works' };
if ([SELECT COUNT() FROM Account WHERE Name IN :names] > 0) {
  seedHistory(names);
  return;
}
List<Account> accounts = new List<Account>{
  new Account(Name = 'Northwind Traders', Industry = 'Retail', AnnualRevenue = 48200000, BillingCity = 'Seattle'),
  new Account(Name = 'Contoso Retail', Industry = 'Retail', AnnualRevenue = 12750000, BillingCity = 'Chicago'),
  new Account(Name = 'Fabrikam Banking', Industry = 'Banking', AnnualRevenue = 310000000, BillingCity = 'Frankfurt'),
  new Account(Name = 'Tailspin Technology', Industry = 'Technology', AnnualRevenue = 950000, BillingCity = 'Austin'),
  new Account(Name = 'Wide World Importers', Industry = 'Retail', AnnualRevenue = 2400000, BillingCity = 'Rotterdam'),
  new Account(Name = 'Adventure Works', Industry = 'Technology', AnnualRevenue = 87300000, BillingCity = 'Munich')
};
insert accounts;
List<Opportunity> opportunities = new List<Opportunity>();
Integer i = 0;
for (Account account : accounts) {
  opportunities.add(new Opportunity(Name = account.Name + ' - Renewal', AccountId = account.Id, StageName = 'Negotiation/Review', Amount = 25000 + i * 17500, CloseDate = Date.today().addDays(7 + i * 5)));
  opportunities.add(new Opportunity(Name = account.Name + ' - Expansion', AccountId = account.Id, StageName = 'Prospecting', Amount = 120000 + i * 40000, CloseDate = Date.today().addDays(30 + i * 9)));
  i++;
}
insert opportunities;
seedHistory(names);

// Account types and closed opportunities of this and last year, for the account
// card and the pipeline stats. Safe to run again: it only runs once per org.
void seedHistory(List<String> names) {
  if ([SELECT COUNT() FROM Opportunity WHERE Name LIKE '% - Won %'] > 0) {
    return;
  }
  List<Account> accounts = [SELECT Id, Name, Type FROM Account WHERE Name IN :names ORDER BY Name];
  Integer year = Date.today().year();
  List<Opportunity> closed = new List<Opportunity>();
  Integer i = 0;
  for (Account account : accounts) {
    account.Type = Math.mod(i, 3) == 2 ? 'Customer - Channel' : 'Customer - Direct';
    closed.add(new Opportunity(Name = account.Name + ' - Won ' + year, AccountId = account.Id, StageName = 'Closed Won', Amount = 90000 + i * 30000, CloseDate = Date.newInstance(year, 1 + Math.mod(i, 6), 10)));
    closed.add(new Opportunity(Name = account.Name + ' - Won ' + (year - 1), AccountId = account.Id, StageName = 'Closed Won', Amount = 80000 + i * 20000, CloseDate = Date.newInstance(year - 1, 3 + Math.mod(i, 6), 12)));
    if (Math.mod(i, 2) == 0) {
      closed.add(new Opportunity(Name = account.Name + ' - Lost ' + year, AccountId = account.Id, StageName = 'Closed Lost', Amount = 40000, CloseDate = Date.newInstance(year, 2 + Math.mod(i, 6), 20)));
    }
    closed.add(new Opportunity(Name = account.Name + ' - Lost ' + (year - 1), AccountId = account.Id, StageName = 'Closed Lost', Amount = 50000, CloseDate = Date.newInstance(year - 1, 4 + Math.mod(i, 6), 22)));
    i++;
  }
  update accounts;
  insert closed;
}

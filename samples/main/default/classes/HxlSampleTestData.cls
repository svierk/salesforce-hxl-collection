/**
 * Test data of the HXL Collection samples: accounts in two industries, open and
 * closed opportunities of this and last year, and a user without access to
 * accounts and opportunities.
 */
@IsTest
public class HxlSampleTestData {
  public static final String RETAIL_BIG = 'Zephyrine Retail Big';
  public static final String RETAIL_SMALL = 'Zephyrine Retail Small';
  public static final String BANK = 'Zephyrine Bank';

  public static List<Account> create() {
    Integer year = Date.today().year();
    List<Account> accounts = new List<Account>{
      new Account(
        Name = RETAIL_BIG,
        Industry = 'Retail',
        AnnualRevenue = 5000000,
        BillingCity = 'Seattle',
        BillingCountry = 'USA',
        Type = 'Customer - Direct'
      ),
      new Account(Name = RETAIL_SMALL, Industry = 'Retail', AnnualRevenue = 900000),
      new Account(
        Name = BANK,
        Industry = 'Banking',
        AnnualRevenue = 70000000,
        BillingCity = 'Frankfurt',
        Type = 'Customer - Channel'
      )
    };
    insert accounts;
    Id big = accounts[0].Id;
    Id bank = accounts[2].Id;
    insert new List<Opportunity>{
      // open: two of them close in the next 30 days
      new Opportunity(
        Name = 'Big Renewal',
        AccountId = big,
        StageName = 'Prospecting',
        Amount = 10000,
        CloseDate = Date.today().addDays(5)
      ),
      new Opportunity(
        Name = 'Big Expansion',
        AccountId = big,
        StageName = 'Prospecting',
        Amount = 30000,
        CloseDate = Date.today().addDays(60)
      ),
      new Opportunity(
        Name = 'Bank Renewal',
        AccountId = bank,
        StageName = 'Prospecting',
        Amount = 50000,
        CloseDate = Date.today().addDays(10)
      ),
      // this year: 2 won, 1 lost
      new Opportunity(
        Name = 'Big Won Now',
        AccountId = big,
        StageName = 'Closed Won',
        Amount = 60000,
        CloseDate = Date.newInstance(year, 1, 10)
      ),
      new Opportunity(
        Name = 'Bank Won Now',
        AccountId = bank,
        StageName = 'Closed Won',
        Amount = 60000,
        CloseDate = Date.newInstance(year, 1, 11)
      ),
      new Opportunity(
        Name = 'Bank Lost Now',
        AccountId = bank,
        StageName = 'Closed Lost',
        Amount = 5000,
        CloseDate = Date.newInstance(year, 1, 12)
      ),
      // last year: 1 won, 1 lost
      new Opportunity(
        Name = 'Big Won Before',
        AccountId = big,
        StageName = 'Closed Won',
        Amount = 100000,
        CloseDate = Date.newInstance(year - 1, 6, 1)
      ),
      new Opportunity(
        Name = 'Big Lost Before',
        AccountId = big,
        StageName = 'Closed Lost',
        Amount = 5000,
        CloseDate = Date.newInstance(year - 1, 6, 2)
      )
    };
    return accounts;
  }

  /** A user with the Minimum Access profile: no access to accounts or opportunities. */
  public static User restrictedUser() {
    Profile profile = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' LIMIT 1];
    String unique = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
    User user = new User(
      ProfileId = profile.Id,
      LastName = 'Zephyrine Restricted',
      Alias = 'zrestr',
      Email = 'zephyrine.restricted@example.com',
      Username = 'zephyrine.restricted.' + unique + '@example.com.test',
      TimeZoneSidKey = 'Europe/Berlin',
      LocaleSidKey = 'en_US',
      LanguageLocaleKey = 'en_US',
      EmailEncodingKey = 'UTF-8'
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert user;
    }
    return user;
  }
}

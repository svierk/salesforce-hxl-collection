/**
 * Sample tool of the Salesforce HXL Collection: the key figures of the sales
 * pipeline as an HxlView.Stats - open pipeline, deals closing soon, won
 * revenue and win rate against last year - which hxlStatsWidget renders.
 */
global with sharing class HxlSamplePipelineStats {
  private static final Integer SOON_DAYS = 30;

  global class Request {
    @InvocableVariable(
      label='Industry'
      description='Industry of the accounts, such as Retail or Banking. Leave empty for all industries.'
    )
    global String industry;
  }

  @InvocableMethod(
    label='Get Pipeline Stats'
    description='Shows the key figures of the sales pipeline: open pipeline, deals closing in the next 30 days, revenue won this year and the win rate, with the change against last year. Use it for questions like "How is our pipeline?" or "Pipeline stats for Retail".'
    category='HXL Collection Samples'
  )
  global static List<HxlView.StatsResult> getPipelineStats(List<Request> requests) {
    List<HxlView.StatsResult> results = new List<HxlView.StatsResult>();
    for (Request request : requests) {
      results.add(new HxlView.StatsResult(build(request)));
    }
    return results;
  }

  private static HxlView.Stats build(Request request) {
    String industry = String.isBlank(request?.industry) ? null : request.industry.trim();
    HxlView.Stats view = new HxlView.Stats('Pipeline')
      .withCaption((industry == null ? 'All industries' : industry) + ' · ' + String.valueOf(Date.today().year()));
    try {
      Figures open = figures('IsClosed = false', industry);
      if (open.deals == 0 && figures('IsClosed = true', industry).deals == 0) {
        return view.whenEmpty(industry == null ? 'No opportunities yet.' : 'No opportunities in ' + industry + '.');
      }
      Figures soon = figures('IsClosed = false AND CloseDate = NEXT_N_DAYS:' + SOON_DAYS, industry);
      Figures wonNow = figures('IsWon = true AND CloseDate = THIS_YEAR', industry);
      Figures wonBefore = figures('IsWon = true AND CloseDate = LAST_YEAR', industry);
      Figures closedNow = figures('IsClosed = true AND CloseDate = THIS_YEAR', industry);
      Figures closedBefore = figures('IsClosed = true AND CloseDate = LAST_YEAR', industry);

      view.add(new HxlView.Stat('Open pipeline', HxlFormat.money(open.amount)).withTrend(deals(open.deals), 0));
      view.add(
        new HxlView.Stat('Closing in ' + SOON_DAYS + ' days', HxlFormat.money(soon.amount))
          .withTrend(deals(soon.deals), 0)
      );
      view.add(wonStat(wonNow, wonBefore));
      view.add(winRateStat(winRate(wonNow, closedNow), winRate(wonBefore, closedBefore)));
      return view.addAction(
        HxlView.sendMessage('Closing next', 'Show the open opportunities closing next.').asPrimary()
      );
    } catch (QueryException e) {
      return view.withError('You do not have access to opportunities.');
    }
  }

  /** Revenue won this year, with the change against last year when there was revenue then. */
  private static HxlView.Stat wonStat(Figures wonNow, Figures wonBefore) {
    HxlView.Stat won = new HxlView.Stat('Won this year', HxlFormat.money(wonNow.amount));
    if (wonBefore.amount > 0) {
      Decimal change = (wonNow.amount - wonBefore.amount) * 100 / wonBefore.amount;
      won.withTrend(signed(change.setScale(0)) + ' % vs. last year', sign(change));
    }
    return won;
  }

  /** Win rate this year, with the change in points when deals were closed in both years. */
  private static HxlView.Stat winRateStat(Decimal rateNow, Decimal rateBefore) {
    HxlView.Stat rate = new HxlView.Stat('Win rate', rateNow == null ? '' : HxlFormat.num(rateNow) + ' %');
    if (rateNow != null && rateBefore != null) {
      Decimal points = rateNow - rateBefore;
      rate.withTrend(signed(points) + ' pts vs. last year', sign(points));
    }
    return rate;
  }

  private class Figures {
    public Integer deals = 0;
    public Decimal amount = 0;
  }

  private static Figures figures(String condition, String industry) {
    List<AggregateResult> rows = (List<AggregateResult>) Database.queryWithBinds(
      'SELECT COUNT(Id) deals, SUM(Amount) amount FROM Opportunity WHERE ' +
        condition +
        (industry == null ? '' : ' AND Account.Industry = :industry'),
      new Map<String, Object>{ 'industry' => industry },
      AccessLevel.USER_MODE
    );
    Figures result = new Figures();
    result.deals = (Integer) rows[0].get('deals');
    Decimal amount = (Decimal) rows[0].get('amount');
    result.amount = amount == null ? 0 : amount;
    return result;
  }

  /** Won deals in percent of the closed ones, or null when none were closed. */
  private static Decimal winRate(Figures won, Figures closed) {
    return closed.deals == 0 ? null : (Decimal.valueOf(won.deals) * 100 / closed.deals).setScale(0);
  }

  private static String deals(Integer count) {
    return count == 1 ? '1 deal' : count + ' deals';
  }

  private static String signed(Decimal value) {
    return (value > 0 ? '+' : '') + HxlFormat.num(value);
  }

  private static Integer sign(Decimal value) {
    return value > 0 ? 1 : (value < 0 ? -1 : 0);
  }
}

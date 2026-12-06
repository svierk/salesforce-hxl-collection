/**
 * View models of the Salesforce HXL Collection. A tool shapes its records into
 * one of these views; the collection's widgets and Lightning types render it in
 * Claude, ChatGPT, Slackbot and the Agentforce panel.
 *
 * Contract: no nulls leave Apex, every condition is a Boolean, every display
 * value is text. Views only gain optional fields within a major version.
 */
global with sharing class HxlView {
  // ─── Results: what an invocable action returns ─────────────────────────

  global class ItemListResult {
    @InvocableVariable(label='View' description='The list, as the HXL item list widget shows it')
    global ItemList view;

    global ItemListResult() {
      this.view = new ItemList();
    }

    global ItemListResult(ItemList view) {
      this.view = view;
    }
  }

  global class CardResult {
    @InvocableVariable(label='View' description='The record card, as the HXL card widget shows it')
    global Card view;

    global CardResult() {
      this.view = new Card();
    }

    global CardResult(Card view) {
      this.view = view;
    }
  }

  global class StatsResult {
    @InvocableVariable(label='View' description='The key figures, as the HXL stats widget shows them')
    global Stats view;

    global StatsResult() {
      this.view = new Stats();
    }

    global StatsResult(Stats view) {
      this.view = view;
    }
  }

  // ─── Shared parts ──────────────────────────────────────────────────────

  @JsonAccess(serializable='always' deserializable='always')
  global class Action {
    @AuraEnabled
    global String label = '';
    @AuraEnabled
    global String url = '';
    @AuraEnabled
    global String message = '';
    @AuraEnabled
    global Boolean isLink = false;
    @AuraEnabled
    global Boolean isMessage = false;
    @AuraEnabled
    global Boolean isPrimary = false;

    global Action asPrimary() {
      isPrimary = true;
      return this;
    }
  }

  /** A button that opens a URL, such as the record or the app where the user acts. */
  global static Action openLink(String label, String url) {
    Action action = new Action();
    action.label = text(label);
    action.url = text(url);
    action.isLink = true;
    return action;
  }

  /** A button that posts the user's next question, which the client answers with another tool. */
  global static Action sendMessage(String label, String message) {
    Action action = new Action();
    action.label = text(label);
    action.message = text(message);
    action.isMessage = true;
    return action;
  }

  /** A button that opens a record in Lightning Experience, with the org's URL. */
  global static Action openRecord(String label, Id recordId) {
    return openLink(
      label,
      recordId == null ? '' : URL.getOrgDomainUrl().toExternalForm() + '/lightning/r/' + recordId + '/view'
    );
  }

  // ─── ItemList: rankings, leaderboards, short lists ─────────────────────

  @JsonAccess(serializable='always' deserializable='always')
  global class ItemList {
    @AuraEnabled
    global String title = '';
    @AuraEnabled
    global String subtitle = '';
    @AuraEnabled
    global String badge = '';
    @AuraEnabled
    global String message = '';
    @AuraEnabled
    global Boolean hasSubtitle = false;
    @AuraEnabled
    global Boolean hasBadge = false;
    @AuraEnabled
    global Boolean hasMessage = false;
    @AuraEnabled
    global Boolean isError = false;
    @AuraEnabled
    global Boolean hasItems = false;
    @AuraEnabled
    global Boolean hasActions = false;
    @AuraEnabled
    global Boolean isRanked = false;
    @AuraEnabled
    global List<Item> items = new List<Item>();
    @AuraEnabled
    global List<Action> actions = new List<Action>();

    global ItemList() {
      this('');
    }

    global ItemList(String title) {
      this.title = text(title);
    }

    global ItemList withSubtitle(String value) {
      subtitle = text(value);
      hasSubtitle = String.isNotBlank(value);
      return this;
    }

    global ItemList withBadge(String value) {
      badge = text(value);
      hasBadge = String.isNotBlank(value);
      return this;
    }

    /** Numbers the items 1, 2, 3 unless an item brings its own rank. */
    global ItemList asRanking() {
      isRanked = true;
      return this;
    }

    global ItemList add(Item item) {
      if (isRanked && String.isBlank(item.rank)) {
        item.rank = String.valueOf(items.size() + 1);
      }
      items.add(item);
      hasItems = true;
      return this;
    }

    global ItemList addAction(Action action) {
      hasActions = addTo(actions, action);
      return this;
    }

    /** Shown instead of the items when there are none. */
    global ItemList whenEmpty(String value) {
      if (!hasItems && String.isNotBlank(value)) {
        message = value;
        hasMessage = true;
      }
      return this;
    }

    global ItemList withError(String value) {
      message = text(value);
      hasMessage = String.isNotBlank(value);
      isError = hasMessage;
      return this;
    }
  }

  @JsonAccess(serializable='always' deserializable='always')
  global class Item {
    @AuraEnabled
    global String rank = '';
    @AuraEnabled
    global String title = '';
    @AuraEnabled
    global String subtitle = '';
    @AuraEnabled
    global String value = '';
    @AuraEnabled
    global String badge = '';
    @AuraEnabled
    global String initials = '';
    @AuraEnabled
    global Boolean hasSubtitle = false;
    @AuraEnabled
    global Boolean hasValue = false;
    @AuraEnabled
    global Boolean hasBadge = false;

    global Item() {
      this('');
    }

    global Item(String title) {
      this.title = text(title);
      this.initials = HxlFormat.initials(title);
    }

    global Item withSubtitle(String value) {
      subtitle = text(value);
      hasSubtitle = String.isNotBlank(value);
      return this;
    }

    /** The figure on the right, already formatted - see HxlFormat. */
    global Item withValue(String value) {
      this.value = text(value);
      hasValue = String.isNotBlank(value);
      return this;
    }

    global Item withBadge(String value) {
      badge = text(value);
      hasBadge = String.isNotBlank(value);
      return this;
    }
  }

  // ─── Card: one record ──────────────────────────────────────────────────

  @JsonAccess(serializable='always' deserializable='always')
  global class Card {
    @AuraEnabled
    global String title = '';
    @AuraEnabled
    global String subtitle = '';
    @AuraEnabled
    global String badge = '';
    @AuraEnabled
    global String initials = '';
    @AuraEnabled
    global String message = '';
    @AuraEnabled
    global Boolean hasSubtitle = false;
    @AuraEnabled
    global Boolean hasBadge = false;
    @AuraEnabled
    global Boolean hasMessage = false;
    @AuraEnabled
    global Boolean isError = false;
    @AuraEnabled
    global Boolean hasFields = false;
    @AuraEnabled
    global Boolean hasActions = false;
    @AuraEnabled
    global List<Field> fields = new List<Field>();
    @AuraEnabled
    global List<Action> actions = new List<Action>();

    global Card() {
      this('');
    }

    global Card(String title) {
      this.title = text(title);
      this.initials = HxlFormat.initials(title);
    }

    global Card withSubtitle(String value) {
      subtitle = text(value);
      hasSubtitle = String.isNotBlank(value);
      return this;
    }

    global Card withBadge(String value) {
      badge = text(value);
      hasBadge = String.isNotBlank(value);
      return this;
    }

    /** A label and its value, already formatted; an empty value shows as a dash. */
    global Card addField(String label, String value) {
      Field field = new Field();
      field.label = text(label);
      field.value = String.isBlank(value) ? '—' : value;
      fields.add(field);
      hasFields = true;
      return this;
    }

    global Card addAction(Action action) {
      hasActions = addTo(actions, action);
      return this;
    }

    /** Shown instead of the fields when there is no record to show. */
    global Card whenEmpty(String value) {
      if (!hasFields && String.isNotBlank(value)) {
        message = value;
        hasMessage = true;
      }
      return this;
    }

    global Card withError(String value) {
      message = text(value);
      hasMessage = String.isNotBlank(value);
      isError = hasMessage;
      return this;
    }
  }

  @JsonAccess(serializable='always' deserializable='always')
  global class Field {
    @AuraEnabled
    global String label = '';
    @AuraEnabled
    global String value = '';
  }

  // ─── Stats: a row of key figures ───────────────────────────────────────

  @JsonAccess(serializable='always' deserializable='always')
  global class Stats {
    @AuraEnabled
    global String title = '';
    @AuraEnabled
    global String caption = '';
    @AuraEnabled
    global String message = '';
    @AuraEnabled
    global Boolean hasCaption = false;
    @AuraEnabled
    global Boolean hasMessage = false;
    @AuraEnabled
    global Boolean isError = false;
    @AuraEnabled
    global Boolean hasStats = false;
    @AuraEnabled
    global Boolean hasActions = false;
    @AuraEnabled
    global List<Stat> stats = new List<Stat>();
    @AuraEnabled
    global List<Action> actions = new List<Action>();

    global Stats() {
      this('');
    }

    global Stats(String title) {
      this.title = text(title);
    }

    global Stats withCaption(String value) {
      caption = text(value);
      hasCaption = String.isNotBlank(value);
      return this;
    }

    global Stats add(Stat stat) {
      stats.add(stat);
      hasStats = true;
      return this;
    }

    global Stats addAction(Action action) {
      hasActions = addTo(actions, action);
      return this;
    }

    /** Shown instead of the figures when there are none. */
    global Stats whenEmpty(String value) {
      if (!hasStats && String.isNotBlank(value)) {
        message = value;
        hasMessage = true;
      }
      return this;
    }

    global Stats withError(String value) {
      message = text(value);
      hasMessage = String.isNotBlank(value);
      isError = hasMessage;
      return this;
    }
  }

  @JsonAccess(serializable='always' deserializable='always')
  global class Stat {
    @AuraEnabled
    global String label = '';
    @AuraEnabled
    global String value = '';
    @AuraEnabled
    global String trend = '';
    @AuraEnabled
    global Boolean hasTrend = false;
    @AuraEnabled
    global Boolean isPositive = false;
    @AuraEnabled
    global Boolean isNegative = false;
    @AuraEnabled
    global Boolean isNeutral = false;

    global Stat() {
      this('', '');
    }

    /** A figure and its label; the value already formatted - see HxlFormat. */
    global Stat(String label, String value) {
      this.label = text(label);
      this.value = String.isBlank(value) ? '—' : value;
    }

    /** A trend line under the figure: direction 1 is good news, -1 bad news, 0 neutral. */
    global Stat withTrend(String value, Integer direction) {
      trend = text(value);
      hasTrend = String.isNotBlank(value);
      isPositive = hasTrend && direction != null && direction > 0;
      isNegative = hasTrend && direction != null && direction < 0;
      isNeutral = hasTrend && !isPositive && !isNegative;
      return this;
    }
  }

  // ─── Helpers ───────────────────────────────────────────────────────────

  /** Adds an action and keeps at most one primary; returns true. */
  private static Boolean addTo(List<Action> actions, Action action) {
    if (action.isPrimary) {
      for (Action other : actions) {
        other.isPrimary = false;
      }
    }
    actions.add(action);
    return true;
  }

  private static String text(String value) {
    return value == null ? '' : value;
  }
}

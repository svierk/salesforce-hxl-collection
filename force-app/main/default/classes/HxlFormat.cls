/**
 * Formats values as text for HXL views, in the asking user's locale. Widgets of
 * the collection contain no formulas: a formula that fails in the renderer
 * fails the whole tool call, so every number, amount and date arrives as text.
 */
global with sharing class HxlFormat {
  /** Up to two initials for an avatar: "Edge Communications" -> "EC". */
  global static String initials(String name) {
    if (String.isBlank(name)) {
      return '';
    }
    String result = '';
    for (String part : name.trim().split('\\s+')) {
      if (result.length() == 2) {
        break;
      }
      if (part.length() > 0 && part.substring(0, 1).isAlphanumeric()) {
        result += part.substring(0, 1).toUpperCase();
      }
    }
    return result;
  }

  /** A number with the user's grouping and decimal separators; '' for null. */
  global static String num(Decimal value) {
    return value == null ? '' : value.format();
  }

  /** An amount in the org's corporate currency, shortened: 1.2M, 350K. */
  global static String money(Decimal value) {
    if (value == null) {
      return '';
    }
    Decimal abs = value.abs();
    String suffix = '';
    Decimal shown = value;
    if (abs >= 1000000000) {
      shown = value / 1000000000;
      suffix = 'B';
    } else if (abs >= 1000000) {
      shown = value / 1000000;
      suffix = 'M';
    } else if (abs >= 1000) {
      shown = value / 1000;
      suffix = 'K';
    }
    return UserInfo.getDefaultCurrency() + ' ' + shown.setScale(suffix == '' ? 0 : 1).format() + suffix;
  }

  /** A date in the user's locale; '' for null. */
  global static String day(Date value) {
    return value == null ? '' : value.format();
  }
}

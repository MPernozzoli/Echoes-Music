/**
 * How big a phrase is set: the number of average characters that should fit on one line.
 * Shared by the template (first moment) and the browser script (all the others), so nothing jumps.
 */
export function phraseMeasure(lead: string, last: string): number {
  return Math.max(last.length + 0.5, Math.round((10 + (lead.length + last.length) * 0.2) * 10) / 10);
}

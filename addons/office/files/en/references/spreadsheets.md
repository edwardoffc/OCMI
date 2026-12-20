# Workbooks in Excel and Google Sheets

Identify the target editor, editable format, data sources and decisions the workbook supports. Keep a short list on one sheet with clear headers and any needed total. Give a larger model separate areas for inputs, assumptions, calculations and results. For a new workbook without a chosen style, recommend a layout and offer alternatives that suit the size and purpose of the sheet. See [Office formatting and editing](styles.md) for hierarchy, emphasis and print layout.

## Set up a register

1. Preserve a baseline and import into a working copy. For CSV, set the encoding and delimiter explicitly, then check Cyrillic, quoted fields and the target locale. Assign types before conversion. Keep IDs such as `0017` as text, resolve ambiguous dates against the source, and check that a displayed 15% stores `0.15`. Label the units and currency in the header or provide a currency column. Convert currencies using documented rates before combining amounts.
2. Use one header row and one record per row. Use an Excel table or a managed range or table in Sheets. Add filters and frozen headers when they help. Sort whole records together. Use data validation for allowed values and conditional formatting to surface exceptions. Check the range selected for printing, header repetition and clipping at the intended paper size.
3. Try a new row, a blank optional cell, a blank required cell, a duplicate ID and an invalid status. Verify the validation response and check that formulas, filters and totals include the new row. For a one-sheet list with amounts 100, 200 and 300, check that editing 200 to 250 changes the total from 600 to 650.

Reopen every required export. Compare row counts, IDs, dates, numeric types and control totals with the source. Treat CSV as a single tabular extract and record any workbook features it drops, such as formatting, formulas and validation. After XLSX conversion, also verify formulas, table ranges, charts and validation in the receiving editor. Record any differences that affect use.

After saving XLSX, compare calculation settings and print areas with the baseline. Change an input on a copy, recalculate and reopen it. Check the affected formulas, displayed values and chart data together. If the export loses settings or leaves stale results, return to a copy of the original, use a tool that preserves those features and repeat the test.

### Check a register that grows

For example, store IDs in A, dates in B, sites in C, statuses in D and hours in E. Use a unique ID per estimate. For confirmed hours, use `SUMIFS(E6:E13,D6:D13,"Confirmed")` after checking each record. Flag both copies of a duplicate ID. A confirmed zero counts as a record. A blank pending estimate stays unknown. Withhold affected results until invalid rows are fixed, including rows pasted past validation.

Add a confirmed 5 hours to 6, 9 and 0. Expect the total to rise from 15 to 20. Filter to pending estimates. The all-records total should stay at 20. For a visible-only total, label it separately and test it with the filter applied. With a fixed range, state its capacity. Before it fills, extend validation, calculations, filters, chart sources and printing together. Test the first row beyond the previous limit.

In Sheets, try typing a value outside the list. A dropdown may only warn. If rejection is required, use a strict range rule and repeat the edit. Check the chart labels and the print area again after XLSX export, even if the paper size was preserved.

## Build and verify calculations

- Use exact-match lookups for IDs. Flag missing or duplicate keys before using lookup results. Use conditional sums for periods and categories. Define what blanks, zero amounts and negative amounts mean. For example, a zero payment can be valid, while a blank payment awaiting verification needs a separate status. Surface broken references and division by zero. Return a labeled undefined percentage variance when the budget is zero.
- Use dynamic arrays where the target editor supports the required formulas. Test that a new row expands the output and that a blocked spill is visible. Refresh pivot tables and check that the source includes newly added rows. Compare pivot totals and chart series with independent sums from the detail rows. Label the period and units on outputs.
- Keep budget, actuals and forecast distinguishable. State the sign convention, cash timing and point of rounding. For a synthetic January forecast in one currency, start with cash of 1,000, then add receipts of 600 and subtract payments of 450. Expect closing cash of 1,150. Against budgeted payments of 400, expect an unfavorable variance of 50. Reduce receipts by 10% for a sensitivity check and expect closing cash of 1,090. Add February with receipts of 500 and payments of 400. Check that January closing cash carries into February and that February closes at 1,250 in the base scenario and 1,190 with the January change. Recalculate and compare both results with independent arithmetic. Inspect formula coverage, rounding, references and downstream summaries after the edit.

Keep one scenario selector. Select the active monthly rates once, then run the same forecast with those rates. Change a single later rate, check that earlier results stay fixed and restore the baseline. Test a missing active rate separately from an empty alternative. Compare payments and closing cash to an independent calculation in minor currency units. Three amounts of 0.336 total 1.02 when rounded individually to two decimals and 1.01 when rounding the sum. Use the result that follows the workbook’s stated rule.

## Make data processing repeatable

Keep raw inputs available. Write down the expected file, columns and key, then stage the import, cleanup and join. Check row counts and totals before and after each step. For example, join three invoices to a customer lookup by customer ID. Expect three invoice rows and the same invoice total after a valid match. When the lookup contains a duplicate customer ID or an invoice has no match, flag the affected key and hold the report at its last verified version. Apply corrections to the working inputs, rerun and check that a second run produces the same rows and totals without duplicating records.

| Approach | Where to assess it |
| --- | --- |
| Power Query | Test the import steps on a local snapshot. Check type conversion, join cardinality and missing columns on refresh. |
| Excel Data Model and DAX | Check unique keys on the lookup side, relationship direction and a measure under two filter selections. Reconcile the grand total separately, especially for ratios. |
| VBA or Office Scripts | VBA in desktop Excel with a macro-capable file such as XLSM. Office Scripts in a supported Excel environment with the required access. |
| Apps Script | Google Sheets with the required permissions. Verify how the script runs in the intended Sheets file. |
| Formulas, pivot tables or a documented staging process | Use compatible formulas or a checked values extract when the destination lacks the required connection, model or scripting feature. |

On isolated copies with synthetic inputs, test repeat runs, missing files or columns, and recovery after a failed refresh. Never run untrusted code or refresh a live connection during a trial. Compare formulas and check the macro project before and after a save. If preservation is uncertain, leave the original untouched and write a separate extract. An XLSX export cannot carry VBA. Report unsupported features and any automation left untested.

## Check in the target editor

- **Excel.** Reopen the workbook, recalculate and verify table expansion, formulas and references, validation, pivot sources and chart series. Check print preview. If the workbook includes a model, query or automation, record which functions were exercised in that Excel environment.
- **Google Sheets.** Reopen the Sheets file, check locale, values and formulas, and repeat the edits to verify ranges, validation, filters, pivots and charts. Review the intended print output. If delivering an XLSX copy, reopen it in Excel and verify the features it needs there.

Record the editor and format, expected and observed results, conversion losses and checks still outstanding. A preview helps check layout. Use the target editor to confirm recalculation and refresh behavior.

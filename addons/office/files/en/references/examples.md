# Office examples

These requests use fictional data from a neighborhood repair workshop.

## Style for a new document

> Create an editable document with equipment setup instructions for workshop volunteers.

> I recommend Technical because numbered steps are easy to follow while setting
> up equipment. Modern is another option if you want a quick overview with
> short sections and clear headings. Which style would you prefer?

Wait for the user's choice before formatting. If the request already names
a style, use it without asking again.

## Editable document

> In the editable DOCX for workshop volunteers, change “Room check pending”
> to “Room check complete” in the summary. The same phrase in the appendix
> records the status at the last shift handover. Keep the checklist editable.

Reopen the DOCX and check both occurrences against the original. Confirm that
the summary has the new status, the appendix still records “Room check pending,”
and you can edit a checklist item. See [editable documents](documents.md).

## Spreadsheet

> Make an editable workbook for workshop setup. In row 2, enter 8 tool kits
> at 3 minutes each. In row 3, enter 5 workstations at 4 minutes each. Put
> quantity in B, minutes per item in C, and setup time in D. Show the total.
> Then change the number of tool kits to 10.

Use `=B2*C2` in D2, `=B3*C3` in D3, and `=D2+D3` for the total in D4.
The initial total is 24 + 20 = 44 minutes. After changing B2 to 10,
reopen the workbook and check that D2 recalculates to 30 and D4 to 50.
See [spreadsheets](spreadsheets.md).

## Presentation

> Make three editable slides for workshop organizers. Open with a proposal to
> try two check-in tables again. Compare the median waits from two sessions in
> an editable bar chart. The session with one table had a median wait of 14 minutes.
> The session with two tables had a median of 9 minutes. Close by asking the
> check-in lead to measure the wait at the next session. Then correct the second
> median to 11 minutes.

Reopen the deck and check that the chart data and visible bars show 14 and 11,
the units are minutes, and the closing slide still asks for the next measurement.
See [editable presentations](presentations.md).

## Print PDF

> Export the editable volunteer rota to a separate A4 portrait PDF. The rota
> spans two pages. Repeat the column headings on the second page and keep the
> shift times and duties readable in grayscale.

Open the PDF and check the page count, size, headings, and readability.
Compare the shift times and duties against the editable rota. See
[PDF and printing](printing.md).

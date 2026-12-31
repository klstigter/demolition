"""Generates 'Depth Based Sales Pricing - Technical Document.pdf' in this folder.

Run from anywhere:  python docs/generate_depth_pricing_doc.py
All content lives in this script; edit here and re-run, never hand-edit the PDF.
"""
import datetime
import os

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.platypus import (BaseDocTemplate, CondPageBreak, Frame, PageBreak, PageTemplate, Paragraph, Spacer,
                                Table, TableStyle)
from reportlab.platypus.tableofcontents import TableOfContents

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "Depth Based Sales Pricing - Technical Document.pdf")
TITLE = "Depth Based Sales Pricing"
SUBTITLE = "Technical document for review with the end user"

PAGE_W, PAGE_H = A4
LEFT = RIGHT = 18 * mm
CONTENT_W = PAGE_W - LEFT - RIGHT
NAVY = colors.HexColor("#1F3A5F")
BLUE = colors.HexColor("#2E6DA4")
LIGHT = colors.HexColor("#EAF1F8")
LINE = colors.HexColor("#B8C7D9")
AMBER = colors.HexColor("#FFF4D6")
GREY = colors.HexColor("#666666")


def style(name, font="Helvetica", size=9.3, lead=13, **kw):
    return ParagraphStyle(name, fontName=font, fontSize=size, leading=lead, **kw)


B = "Helvetica-Bold"
S = {
    "title": style("title", B, 26, 32, textColor=NAVY, alignment=TA_CENTER),
    "subtitle": style("subtitle", size=13, lead=18, textColor=BLUE, alignment=TA_CENTER),
    "meta": style("meta", size=9.5, lead=14, textColor=GREY, alignment=TA_CENTER),
    "h1": style("h1", B, 16, 20, textColor=NAVY, spaceBefore=6, spaceAfter=8, keepWithNext=1),
    "h2": style("h2", B, 12, 16, textColor=BLUE, spaceBefore=10, spaceAfter=4, keepWithNext=1),
    "body": style("body", spaceAfter=5),
    "bullet": style("bullet", leftIndent=12, bulletIndent=3, spaceAfter=2),
    "cell": style("cell", size=8.2, lead=10.4),
    "cellb": style("cellb", B, 8.2, 10.4, textColor=colors.white),
    "flow": style("flow", size=8.4, lead=11, alignment=TA_CENTER),
    "toc1": style("toc1", B, 10, 15),
    "toc2": style("toc2", size=9, lead=13, leftIndent=14),
}


class Heading(Paragraph):
    def __init__(self, text, level):
        super().__init__(text, S["h1"] if level == 0 else S["h2"])
        self.level, self.plain = level, text


class Doc(BaseDocTemplate):
    def __init__(self, fn):
        super().__init__(fn, pagesize=A4, leftMargin=LEFT, rightMargin=RIGHT, topMargin=20 * mm, bottomMargin=18 * mm,
                         title=TITLE, author="Optimizers - Daily Optimizer", subject=SUBTITLE)
        frame = Frame(self.leftMargin, self.bottomMargin, self.width, self.height, id="f")
        self.addPageTemplates([PageTemplate(id="p", frames=[frame], onPage=self._decor)])

    def _decor(self, canv, doc):
        if doc.page == 1:
            return
        canv.saveState()
        canv.setFont("Helvetica", 7.8)
        canv.setFillColor(GREY)
        canv.setStrokeColor(LINE)
        canv.drawString(LEFT, PAGE_H - 12 * mm, TITLE)
        canv.drawRightString(PAGE_W - RIGHT, PAGE_H - 12 * mm, "DailyOptimizer - for review")
        canv.line(LEFT, PAGE_H - 13.5 * mm, PAGE_W - RIGHT, PAGE_H - 13.5 * mm)
        canv.line(LEFT, 13 * mm, PAGE_W - RIGHT, 13 * mm)
        canv.drawRightString(PAGE_W - RIGHT, 8.5 * mm, "Page %d" % doc.page)
        canv.restoreState()

    def afterFlowable(self, fl):
        if isinstance(fl, Heading):
            key = "h-" + fl.plain
            self.canv.bookmarkPage(key)
            self.notify("TOCEntry", (fl.level, fl.plain, self.page, key))


def h1(st, t):
    st.append(CondPageBreak(60 * mm))
    st.append(Heading(t, 0))


def h2(st, t):
    st.append(CondPageBreak(35 * mm))
    st.append(Heading(t, 1))


def p(st, t):
    st.append(Paragraph(t, S["body"]))


def bullets(st, items):
    for it in items:
        st.append(Paragraph(it, S["bullet"], bulletText="\u2022"))
    st.append(Spacer(1, 4))


def table(st, header, rows, widths):
    data = [[Paragraph(h, S["cellb"]) for h in header]] + [[Paragraph(str(c), S["cell"]) for c in r] for r in rows]
    t = Table(data, colWidths=[w * CONTENT_W for w in widths], repeatRows=1)
    ts = [("BACKGROUND", (0, 0), (-1, 0), NAVY), ("VALIGN", (0, 0), (-1, -1), "TOP"),
          ("GRID", (0, 0), (-1, -1), 0.4, LINE), ("LEFTPADDING", (0, 0), (-1, -1), 4),
          ("RIGHTPADDING", (0, 0), (-1, -1), 4), ("TOPPADDING", (0, 0), (-1, -1), 3),
          ("BOTTOMPADDING", (0, 0), (-1, -1), 3)]
    ts += [("BACKGROUND", (0, i), (-1, i), LIGHT) for i in range(2, len(data), 2)]
    t.setStyle(TableStyle(ts))
    st += [t, Spacer(1, 7)]


def callout(st, text, bg=AMBER):
    t = Table([[Paragraph(text, S["body"])]], colWidths=[CONTENT_W])
    t.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, -1), bg), ("BOX", (0, 0), (-1, -1), 0.6, LINE),
                           ("LEFTPADDING", (0, 0), (-1, -1), 7), ("RIGHTPADDING", (0, 0), (-1, -1), 7),
                           ("TOPPADDING", (0, 0), (-1, -1), 5), ("BOTTOMPADDING", (0, 0), (-1, -1), 3)]))
    st += [t, Spacer(1, 7)]


def flow(st, steps):
    cells, widths, arrow = [], [], 6 * mm
    box = (CONTENT_W - arrow * (len(steps) - 1)) / len(steps)
    for i, s in enumerate(steps):
        if i:
            cells.append(Paragraph("<b>&gt;</b>", S["flow"]))
            widths.append(arrow)
        cells.append(Paragraph(s, S["flow"]))
        widths.append(box)
    t = Table([cells], colWidths=widths)
    ts = [("VALIGN", (0, 0), (-1, -1), "MIDDLE"), ("LEFTPADDING", (0, 0), (-1, -1), 2),
          ("RIGHTPADDING", (0, 0), (-1, -1), 2), ("TOPPADDING", (0, 0), (-1, -1), 6),
          ("BOTTOMPADDING", (0, 0), (-1, -1), 6)]
    for i in range(0, len(cells), 2):
        ts += [("BOX", (i, 0), (i, 0), 0.8, BLUE), ("BACKGROUND", (i, 0), (i, 0), LIGHT)]
    t.setStyle(TableStyle(ts))
    st += [t, Spacer(1, 8)]


# ---------------------------------------------------------------- content
def cover(st):
    st += [Spacer(1, 55 * mm), Paragraph(TITLE, S["title"]), Spacer(1, 6 * mm), Paragraph(SUBTITLE, S["subtitle"]),
           Spacer(1, 25 * mm)]
    st.append(Paragraph("Extension: DailyOptimizer, for Microsoft Dynamics 365 Business Central 29", S["meta"]))
    st.append(Paragraph("Document date: %s" % datetime.date.today().strftime("%d %B %Y"), S["meta"]))
    st.append(Paragraph("Status: revision 4. Built, but not yet published or tested. The feature is switched off by default.", S["meta"]))
    st.append(Spacer(1, 20 * mm))
    callout(st, "<b>Goal.</b> The sales price of drilling items BB010 and BB050 must follow the drilling depth. The "
                "standard Business Central (BC) sales pricing must keep working exactly as it does today, without new "
                "errors.", LIGHT)
    callout(st, "<b>How to read this document.</b> Sections 1 to 4 are for everyone. Sections 5 to 7 contain the technical "
                "design and the tests. Section 8 lists the decisions we need from you.", LIGHT)
    st.append(PageBreak())
    st.append(Paragraph("Contents", S["h1"]))
    t = TableOfContents()
    t.levelStyles = [S["toc1"], S["toc2"]]
    st += [t, PageBreak()]


def sec1(st):
    h1(st, "1. Summary")
    p(st, "Standard BC can vary a price by customer, date, quantity, unit and variant, but not by depth. We propose to add "
          "one field, <b>Depth</b>, to the standard sales price list. BC keeps calculating the price; it only gets one extra "
          "condition to match.")
    bullets(st, [
        "The user enters the depth on the item line of the Day Planning, as today.",
        "If the price list has a line with <b>exactly</b> that depth, BC uses that price.",
        "If there is no exact match, BC follows its <b>standard pricing</b>: the best (lowest) normal price that applies, or the "
        "item card price if there is no normal price line.",
        "The invoice created from the project takes over the price.",
        "The change adds no new error messages or warnings.",
        "A setup switch turns the feature on or off. When it is off, depth prices are hidden and BC only uses the "
        "normal prices.",
    ])
    h2(st, "1.1 Scope")
    table(st, ["Included", "Not included"], [
        ["Sales prices of items on project planning lines and project journal lines, and the project invoice made from them.",
         "Depth on manual sales quotes, orders and invoices. You confirmed that these items are only invoiced from projects."],
        ["Depth on the sales price list and the price worksheet.",
         "Purchase prices, resource prices and line discounts. These stay standard."],
    ], [0.5, 0.5])


def sec2(st):
    h1(st, "2. How the price will work")
    h2(st, "2.1 Price list")
    p(st, "Each price line gets one new field: <b>Depth</b>, in centimetres with two decimals, for example 12.75 or 18.45. "
          "A line with an empty Depth (0) is a normal price line, as today.")
    table(st, ["Item", "Unit", "Depth", "Min. quantity", "Unit price (EUR)", "Used for"], [
        ["BB010", "STUKS", "8.00", "0", "4.00", "Only depth 8.00"],
        ["BB010", "STUKS", "25.00", "0", "12.00", "Only depth 25.00"],
        ["BB010", "STUKS", "(empty)", "1", "20.00", "Normal price"],
        ["BB010", "STUKS", "(empty)", "5", "18.00", "Normal price from 5 pieces"],
    ], [0.12, 0.12, 0.13, 0.16, 0.19, 0.28])
    p(st, "The depth prices are the two examples we received. The normal prices are taken from the price list in the test "
          "environment.")
    h2(st, "2.2 Examples")
    table(st, ["Depth", "Quantity", "Price found", "Result"], [
        ["8.00", "5", "Exact match: 4.00", "5 x 4.00 = EUR 20.00"],
        ["25.00", "5", "Exact match: 12.00", "5 x 12.00 = EUR 60.00"],
        ["12.75", "2", "No line for 12.75. Standard price: 20.00", "2 x 20.00 = EUR 40.00"],
        ["12.75", "8", "No line for 12.75. Standard best price: 18.00", "8 x 18.00 = EUR 144.00"],
        ["8.07", "1", "8.07 is not 8.00. Standard price: 20.00", "1 x 20.00 = EUR 20.00"],
        ["(empty)", "8", "Standard best price: 18.00", "8 x 18.00 = EUR 144.00"],
    ], [0.13, 0.12, 0.43, 0.32])
    bullets(st, [
        "<b>An exact depth price goes first,</b> even if a normal price is lower.",
        "<b>Quantity discounts per depth</b> are possible: add a second line with the same depth and a higher minimum quantity. "
        "BC uses the lowest one that applies.",
        "<b>Minimum quantity still counts.</b> If the only line for a depth needs 5 pieces and the quantity is 3, BC uses the "
        "standard price.",
    ])
    callout(st, "<b>Please note.</b> Every depth that needs its own price must have its own price line. Section 8.1 shows how many different "
                "depths are in use. A typing error, such as 12.57 instead of 12.75, gives the standard price without a message.")
    h2(st, "2.3 Comparison with Variant Code and Unit of Measure")
    p(st, "Depth works like a <b>Variant Code</b> in the standard price list: an exact match goes first, otherwise the normal BC "
          "price applies. Unit of Measure finds its price lines in a similar way, but chooses between them differently.")
    table(st, ["", "Unit of Measure (standard)", "Variant Code (standard)", "Depth (new)"], [
        ["Price lines that match", "Same unit, or empty", "Same variant, or empty", "Same depth, or empty"],
        ["An exact line and an empty line both match", "The <b>lowest price</b> is used", "The <b>exact line</b> is used",
         "The <b>exact line</b> is used"],
        ["No exact line", "Best price of the empty lines, otherwise the item card price", "Same", "Same"],
        ["Price conversion", "A price without a unit is converted with the quantity per unit", "None", "None"],
    ], [0.22, 0.28, 0.25, 0.25])
    p(st, "<b>Example.</b> Suppose the price for depth 25.00 is EUR 25.00 and the normal price is EUR 20.00. If Depth worked like Unit of "
          "Measure, BC would use 20.00 and never the depth price. Because it works like Variant Code, BC uses 25.00.")
    p(st, "<b>Why not use these standard fields instead of a new one?</b> Every depth would need its own variant or unit on every item, "
          "and the user would have to choose it in addition to entering the depth. With units, the invoice would also show a depth "
          "code instead of STUKS.")
    h2(st, "2.4 From planning to invoice")
    flow(st, ["<b>Day Planning item</b><br/>Depth and quantity entered", "<b>Project planning line</b><br/>Price by exact depth, or standard",
              "<b>Project journal</b><br/>Depth and price posted", "<b>Sales invoice</b><br/>Price copied from planning line"])
    p(st, "Depth is stored in one place, the project planning line. The sales tables do not need a Depth field, because each "
          "invoice line is linked to its planning line.")


def sec3(st):
    h1(st, "3. Changing the invoiced quantity")
    p(st, "During the review the question came up whether the quantity can be changed on the invoice itself, with the price "
          "calculated again from the depth. We checked the standard BC source code.")
    callout(st, "<b>Standard BC does not allow it.</b> When a user changes the quantity on an invoice line that comes from a "
                "project, BC stops with the message <i>\"You cannot change the sales line because it is linked to ...\"</i>. "
                "This happens today, without our change.")
    p(st, "BC does this to keep the invoice equal to the quantity registered on the project planning line. If we removed the "
          "check, the invoice and the invoiced quantity on the project could differ. We therefore advise to keep it.")
    p(st, "<b>To invoice a different quantity:</b>")
    bullets(st, [
        "Delete the invoice line. BC makes the quantity available again on the project planning line.",
        "Change <b>Qty. to Transfer to Invoice</b> on the planning line, for example from 5 to 3.",
        "Create the invoice again. With depth 8 cm the result is 3 x 4.00 = EUR 12.00.",
    ])
    p(st, "The price stays correct because it comes from the planning line, where the depth is stored. As an extra safeguard, if "
          "BC or another program recalculates the price of a project invoice line, our code follows the link to the planning "
          "line and uses its depth.")


def sec4(st):
    h1(st, "4. Effect on standard BC sales pricing")
    p(st, "All sales areas in BC share one price calculation. That is why we checked each area that uses it. The main risk is not "
          "an error message but a <b>wrong price without a warning</b>: a sales line without a depth could match the "
          "price lines of all depths, and BC would pick the lowest one.")
    callout(st, "<b>The main protection rule.</b> A line <u>without</u> a depth can only use price lines <u>without</u> a depth. "
                "Depth prices are therefore invisible to every standard process that does not know the depth.")
    h2(st, "4.1 Effect by area")
    p(st, "\"Unchanged\" means: same price and same messages as today, as long as the normal price lines stay in place.")
    table(st, ["Standard area", "Items without depth prices", "BB010 / BB050 with depth prices"], [
        ["Project planning lines and project journal", "Unchanged", "Price of the exact depth. No match or no depth: standard BC price."],
        ["Invoice or credit memo created from a project", "Unchanged", "Price copied from the planning line."],
        ["Posting of project invoices", "Unchanged", "Unchanged. BC uses the price of the planning line."],
        ["Manual sales quotes, orders, invoices, return orders, credit memos", "Unchanged", "Depth prices are not used. Normal price line, otherwise the item card price."],
        ["Service orders and service invoices", "Unchanged", "Same as manual sales."],
        ["Get Price on a sales line", "Unchanged", "Shows depth prices only for a line linked to a project planning line with a depth."],
        ["Sales line discounts, invoice discounts", "Unchanged", "Unchanged. A discount without a depth still applies to a line with a depth."],
        ["Resource prices on projects", "Unchanged", "Not applicable. The filter only works on items."],
        ["Assembly: price rolled up from components", "Unchanged", "Depth prices are not used."],
        ["Price list reports and analysis reports", "Unchanged", "Depth prices are not shown, because these reports do not know a depth."],
        ["Purchase, requisition, item journal prices", "Unchanged", "Unchanged. The filter only works on sales prices."],
        ["Copy Lines and Copy Item", "Unchanged", "The depth is copied together with the price line."],
        ["Price worksheet", "Unchanged", "The depth is kept when new prices are implemented."],
        ["Verify Lines and activating a price list", "Unchanged", "Lines with different depths are not seen as duplicates. Two lines with the same depth still are."],
        ["Synchronisation with Dynamics 365 Sales", "Unchanged", "Not set up in the test environment. If you use it, depth lines must be excluded, because that system has one price per item and unit."],
    ], [0.30, 0.22, 0.48])
    h2(st, "4.2 No new messages")
    p(st, "The change adds no error, warning or confirmation of its own. If a depth has no price line, the user gets the standard "
          "BC price and can continue. Project journals, invoices, reports and external apps are therefore not stopped by a missing "
          "depth price. Existing BC messages, such as the check for duplicate price lines, stay as they are.")


def sec5(st):
    h1(st, "5. Technical design")
    p(st, "Based on the source code of Base Application 29.0.54011.58758. The standard engine, <i>Price Calculation - V16</i>, is not "
          "replaced; we only subscribe to its published events. The subscribers are in codeunit 50743 "
          "Depth Pricing Mgt.")
    h2(st, "5.1 New fields")
    table(st, ["Table", "Field", "Purpose"], [
        ["7001 Price List Line", "50600 Depth, decimal, 0 to 2 decimals", "The exact depth. 0 = normal price line."],
        ["Price Worksheet Line", "50600 Depth, same type", "Must be identical to Price List Line: BC copies these tables with TransferFields."],
        ["7007 Price Calculation Buffer (temporary)", "50600 Depth", "Carries the depth into the price engine."],
        ["50605 Daily Optimizer Setup", "36 Use Depth Pricing", "Main switch, default off."],
    ], [0.32, 0.31, 0.37])
    p(st, "Depth already exists on Job Planning Line, Job Journal Line and Job Ledger Entry. No sales table is extended.")
    h2(st, "5.2 Event subscribers")
    table(st, ["Standard object and event", "What our code does"], [
        ["Job Planning Line - Price and Job Journal Line - Price: <b>OnAfterFillBuffer</b>",
         "Copies Depth to the buffer, rounded to two decimals (items only)."],
        ["Sales Line - Price: <b>OnAfterFillBuffer</b>",
         "Only if Job Contract Entry No. is filled: finds the planning line by that number and copies its Depth."],
        ["Price Calculation Buffer Mgt.: <b>OnAfterSetFilters</b>",
         "Sales prices only. With a depth (items only): price lines with that exact depth or with depth 0. Without a depth, or with "
         "the switch off: only price lines with depth 0."],
        ["Price Calculation - V16: <b>OnAfterIsImprovedLine</b>, <b>OnAfterIsDegradedLine</b>",
         "A price line with the exact depth goes before a normal line, like BC already does for Variant Code (section 2.3)."],
        ["Price List Management: <b>OnAfterSetAssetFilters</b>", "Adds Depth to the check for duplicate lines."],
    ], [0.45, 0.55])
    p(st, "The fallback needs no code of its own. If no line has the exact depth, only normal lines remain and the standard engine "
          "chooses the best price, or the item card price.")
    p(st, "When Depth changes on a planning or journal line, our own field looks up the sales price again. The unit cost is not changed. "
          "The standard discount lookup runs as well, so a line discount typed by hand can be replaced.")
    h2(st, "5.3 Changes in our own objects")
    bullets(st, [
        "<b>Price list pages:</b> show Depth on Price List Lines, Price Worksheet, Get Price Line and Price List Line Review.",
        "<b>Day Planning item lines (page 50742):</b> changing Depth looks up the price again. Lines already transferred to an "
        "invoice are left alone, because BC locks their price.",
        "<b>Day Planning item API (page 50743) and journal API (page 50623):</b> Depth is now set before Quantity, so BC finds the price "
        "for the depth. A unit price sent by the app is kept. In the journal API a sent price of 0 still means that BC looks up the "
        "price. The field names in the API do not change.",
        "<b>Actual depth differs from the planned depth:</b> when the app sends another depth to the journal API, the planning line "
        "gets the price of the actual depth. The invoice uses that price.",
        "<b>Calculate Sales Price on Job Planning Lines:</b> it now also handles items with a depth, for the "
        "lines the user selects, and skips lines that are already transferred to an invoice.",
        "<b>Permission set:</b> no new table permissions. Users without our permission set can keep using standard BC sales.",
    ])
    p(st, "A price typed by the user is kept until the quantity, unit, item or depth of the line changes. BC then looks up the price "
          "again. For depth this is new; for the other fields it is how BC works today.")
    h2(st, "5.4 Where the price list is placed matters")
    p(st, "BC first looks for a price on the project task, then on the project, then on all projects, and only then on the customer "
          "and all customers. If a normal BB010 price exists on a project, BC uses it before a depth price for all customers. This "
          "is standard behaviour. Keep all prices of one drilling item on the same level, "
          "and use the same currency for the depth prices and the normal prices.")


def sec6(st):
    h1(st, "6. How we prevent new errors in standard BC")
    table(st, ["Risk", "What could go wrong", "Prevention"], [
        ["Depth filter only applied when a depth is filled in", "Manual sales lines get the lowest depth price, 4.00.",
         "The filter is always applied. No depth means only normal price lines."],
        ["Error raised inside the price calculation", "Sales entry, reports, posting and APIs stop.",
         "No Error, TestField, Confirm or Commit in the pricing subscribers. No match means the standard price."],
        ["Depths seen as duplicates", "Verify Lines shows them as duplicates, and lines marked for removal are deleted.",
         "Depth is part of the duplicate check, also when the switch is off."],
        ["Small differences in decimals", "An app sends 12.7501 and the price for 12.75 is not found.",
         "The depth is rounded to two decimals before comparing."],
        ["Different field numbers or types", "The price worksheet loses the depth or fails when copying.",
         "Same number and type in both tables, covered by a test."],
        ["User without project permissions", "Reading the planning line causes a permission error on the invoice.",
         "Only read it for project lines, and check read permission first."],
        ["Planning line not found", "A failing Get stops the sales line.", "If not found, continue with the standard price."],
        ["Purchase or resource prices affected", "Costs change.", "The filter only works on sales prices, and only items can have a depth."],
        ["Unexpected problem after go-live", "Wrong prices on new lines.", "Switch off Use Depth Pricing. Prices already on lines stay as they are."],
    ], [0.24, 0.36, 0.40])
    callout(st, "<b>When the switch is turned off again.</b> The standard engine does not know the Depth field. Active depth lines would "
                "then look like normal prices, and BC would pick the lowest. The switch must therefore <u>hide</u> depth lines instead of "
                "ignoring them: when it is off, only price lines without a depth are used, for every sales line. If the extension is "
                "uninstalled, the depth price lines must first be made inactive or deleted.")


def sec7(st):
    h1(st, "7. Test plan")
    p(st, "The feature is only accepted if all tests pass. The standard tests are run <b>before</b> the change, with the switch off and "
          "with the switch on. The results must be the same.")
    h2(st, "7.1 Standard BC must stay the same")
    table(st, ["No.", "Test", "Expected result"], [
        ["S1", "Manual quote, order, invoice, return order and credit memo for an item without depth prices, with and without a price line", "Same price as before"],
        ["S2", "Manual sales order for BB010 while depth prices are active", "Normal price line or item card price, never a depth price; no error"],
        ["S3", "Minimum quantity, customer price, currency, unit of measure and variant", "Same price as before"],
        ["S4", "Line discount and invoice discount", "Same discount as before"],
        ["S5", "Service order with an item and a resource", "Same price as before"],
        ["S6", "Purchase order, requisition line and item journal", "Same cost as before"],
        ["S7", "Get Price on a normal sales line", "No depth prices in the list; no error"],
        ["S8", "Resource price on a project", "Same price as before"],
        ["S9", "Price list: Suggest Lines, Copy Lines, Verify Lines, and price worksheet, without depth", "Same result as before; real duplicates are still found"],
        ["S10", "Copy Item, price list reports, assembly with price roll-up", "Same result as before; no error"],
        ["S11", "Change the quantity on a project invoice line", "The standard BC message, as today"],
        ["S12", "Native project journal without a Day Planning", "Can be posted, as before"],
        ["S13", "A user with sales permissions only opens and edits a sales invoice", "No permission error"],
        ["S14", "Post and correct a project invoice", "Same result as before"],
    ], [0.07, 0.53, 0.40])
    h2(st, "7.2 Depth pricing")
    table(st, ["No.", "Test", "Expected result"], [
        ["D1", "Depth 8, quantity 5", "5 x 4.00 = 20.00"],
        ["D2", "Depth 25, quantity 5", "5 x 12.00 = 60.00"],
        ["D3", "Depth 12.75 and 18.45, each with its own price line", "The price of that line"],
        ["D4", "Depth 8.07, only a line for 8.00", "Standard best price; no message"],
        ["D5", "No match and no normal price line", "Item card price; no message"],
        ["D6", "No match, with normal prices 20.00 (from 1) and 18.00 (from 5), quantity 8", "18.00 per piece"],
        ["D7", "Exact depth price is higher than the normal price", "Exact depth price"],
        ["D8", "Change Depth: 8 to 25, and 8 to a depth without a price", "4.00 becomes 12.00, or the standard price"],
        ["D9", "Depth line with minimum quantity 5, quantity 3", "Standard price"],
        ["D10", "Item API and journal API, with and without a unit price", "The sent price, or the price by depth"],
        ["D11", "Post the project journal without a depth price", "Can be posted; no message"],
        ["D12", "Invoice from the project, full and partial quantity", "Price of the planning line"],
        ["D13", "Recalculate the price of a project invoice line from code", "Same rule, with the depth of the planning line"],
        ["D14", "Two active lines with the same depth, and two with different depths", "Only the first pair is reported as duplicate"],
        ["D15", "Depth copied by Copy Lines and the price worksheet", "Depth kept"],
        ["D16", "Switch off while depth prices are active", "Depth prices are not used anywhere"],
    ], [0.07, 0.53, 0.40])


def sec8(st):
    h1(st, "8. Current data and decisions")
    h2(st, "8.1 Findings in the test environment")
    p(st, "Company CRONUS NL, checked on 31 December 2026. Please check whether they also apply to your live data.")
    bullets(st, [
        "<b>Many different depths are in use:</b> 22 for BB010, from 1 to 23 cm, and 5 for BB050. Examples are 3.15, 5.78, 8.07 and "
        "12.05. With exact matching, each one needs its own price line, otherwise the standard price is used.",
        "The price lines for BB010 and BB050 use unit <b>CM</b>, but all 273 project planning lines for these items use <b>STUKS</b>. BC "
        "would never find these prices. Both the depth prices and the normal prices must be set up in STUKS.",
        "These price lines are still in draft, so BC does not use them yet.",
        "All 273 lines have a unit price of 20.00, which is the item card price.",
        "16 of the 273 lines have no depth. They will use the standard price.",
        "One BB050 line has depth <b>395</b>. This is probably a typing error for 3.95.",
    ])
    h2(st, "8.2 Already agreed in the preparation")
    table(st, ["Subject", "Agreed"], [
        ["Matching of the depth", "Exact depth only, for example 12.75 or 18.45. No ranges and no minimum depth."],
        ["No exact match", "Follow the standard BC best price."],
        ["Existing lines with price 20.00", "Recalculate only the lines the user selects."],
        ["Price sent by an external app", "Keep it."],
        ["Manual sales documents", "Not used for these items, so no Depth field on sales documents."],
    ], [0.38, 0.62])
    h2(st, "8.3 Decisions for this review")
    table(st, ["No.", "Question", "Our advice", "Decision"], [
        ["1", "Which exact depths and prices do you need for BB010 and BB050?", "One list per item, in STUKS.", ""],
        ["2", "What is the normal price when a depth is not in the list?", "Set up a normal price line, or check that the item card price of 20.00 is right. It will be invoiced.", ""],
        ["3", "Are two decimals enough for the depth?", "Yes, as on the planning line today.", ""],
        ["4", "Is it acceptable that the user gets no message when the standard price is used?", "Yes, this keeps standard BC free of new messages.", ""],
        ["5", "Can the standard lock on the quantity of project invoice lines stay (section 3)?", "Yes. Change the quantity through the planning line.", ""],
        ["6", "Do you use Dynamics 365 Sales or another program that reads the BC price lists?", "If so, tell us before we build.", ""],
    ], [0.06, 0.38, 0.34, 0.22])
    h2(st, "8.4 Approval")
    table(st, ["Name", "Role", "Date", "Signature"], [["<br/><br/>", "", "", ""], ["<br/><br/>", "", "", ""]], [0.3, 0.25, 0.17, 0.28])


def build():
    st = []
    cover(st)
    for s in (sec1, sec2, sec3, sec4, sec5, sec6, sec7, sec8):
        s(st)
    Doc(OUT).multiBuild(st)
    print("Written:", OUT)


if __name__ == "__main__":
    build()

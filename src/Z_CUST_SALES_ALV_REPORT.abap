*&---------------------------------------------------------------------*
*& Program Name  : Z_CUST_SALES_ALV_REPORT                            *
*& Description   : Custom ALV Report for Sales Orders                 *
*&                 Displays Sales Order Header + Item data with        *
*&                 Customer Name enrichment from KNA1                  *
*& Author        : KIIT SAP Project                                   *
*& Created On    : 2026                                                *
*& Transaction   : SE38 → Z_CUST_SALES_ALV_REPORT                    *
*&---------------------------------------------------------------------*
*& TABLES USED:                                                        *
*&   VBAK  - Sales Order Header                                       *
*&   VBAP  - Sales Order Item                                         *
*&   KNA1  - Customer Master (General Data)                           *
*&---------------------------------------------------------------------*
*& HOW TO RUN:                                                         *
*&   1. Log in to SAP GUI                                              *
*&   2. Go to SE38 → Enter Z_CUST_SALES_ALV_REPORT → Execute (F8)    *
*&   3. Enter date range / customer / order type filters               *
*&   4. Press Execute (F8) to display the ALV report                  *
*&---------------------------------------------------------------------*

REPORT z_cust_sales_alv_report NO STANDARD PAGE HEADING
                                LINE-SIZE 255.

*----------------------------------------------------------------------*
* TYPE-POOLS
*----------------------------------------------------------------------*
TYPE-POOLS: slis.

*----------------------------------------------------------------------*
* TYPE DEFINITIONS
*----------------------------------------------------------------------*
TYPES:
  BEGIN OF ty_sales_data,
    vbeln   TYPE vbak-vbeln,       " Sales Order Number
    erdat   TYPE vbak-erdat,       " Order Creation Date
    auart   TYPE vbak-auart,       " Sales Order Type
    kunnr   TYPE vbak-kunnr,       " Sold-To Customer Number
    name1   TYPE kna1-name1,       " Customer Name
    posnr   TYPE vbap-posnr,       " Item Number
    matnr   TYPE vbap-matnr,       " Material Number
    arktx   TYPE vbap-arktx,       " Short Text / Item Description
    kwmeng  TYPE vbap-kwmeng,      " Order Quantity
    meins   TYPE vbap-meins,       " Base Unit of Measure
    netpr   TYPE vbap-netpr,       " Net Price per Unit
    netwr   TYPE vbak-netwr,       " Net Order Value
    waerk   TYPE vbak-waerk,       " Document Currency
  END OF ty_sales_data.

*----------------------------------------------------------------------*
* DATA DECLARATIONS
*----------------------------------------------------------------------*
DATA:
  " Output internal table
  gt_sales_data  TYPE TABLE OF ty_sales_data,
  gs_sales_data  TYPE ty_sales_data,

  " ALV-related structures
  gt_fieldcat    TYPE slis_t_fieldcat_alv,
  gs_fieldcat    TYPE slis_fieldcat_alv,
  gs_layout      TYPE slis_layout_alv,
  gs_variant     TYPE disvariant,

  " Intermediate tables
  gt_vbak        TYPE TABLE OF vbak,
  gs_vbak        TYPE vbak,
  gt_vbap        TYPE TABLE OF vbap,
  gs_vbap        TYPE vbap,
  gt_kna1        TYPE HASHED TABLE OF kna1
                   WITH UNIQUE KEY kunnr,
  gs_kna1        TYPE kna1,

  " Program variables
  gv_title       TYPE lvc_title.

*----------------------------------------------------------------------*
* SELECTION SCREEN
*----------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE TEXT-t01.
  SELECT-OPTIONS:
    s_erdat FOR vbak-erdat
            DEFAULT sy-datum OPTION BT SIGN I,   " Creation Date range
    s_auart FOR vbak-auart,                       " Order Type
    s_kunnr FOR vbak-kunnr.                       " Customer Number

  PARAMETERS:
    p_max   TYPE i DEFAULT 500 OBLIGATORY.        " Max records to fetch
SELECTION-SCREEN END OF BLOCK b1.

*----------------------------------------------------------------------*
* INITIALIZATION
*----------------------------------------------------------------------*
INITIALIZATION.
  TEXT-t01 = 'Selection Criteria'.

*----------------------------------------------------------------------*
* AT SELECTION-SCREEN (Input Validation)
*----------------------------------------------------------------------*
AT SELECTION-SCREEN.
  PERFORM validate_input.

*----------------------------------------------------------------------*
* START OF SELECTION (Main Processing)
*----------------------------------------------------------------------*
START-OF-SELECTION.
  PERFORM fetch_data.

  IF gt_sales_data IS INITIAL.
    MESSAGE 'No records found for the given selection criteria.' TYPE 'I'.
  ELSE.
    PERFORM build_fieldcat.
    PERFORM set_layout.
    PERFORM display_alv.
  ENDIF.

*&---------------------------------------------------------------------*
*& FORM: validate_input
*&---------------------------------------------------------------------*
*& Validates selection screen inputs before data fetch
*&---------------------------------------------------------------------*
FORM validate_input.

  " Validate date range
  IF s_erdat-low IS NOT INITIAL
  AND s_erdat-high IS NOT INITIAL
  AND s_erdat-low > s_erdat-high.
    MESSAGE e001(0k) WITH 'End date must be greater than or equal to Start date.'.
  ENDIF.

  " Validate max records
  IF p_max <= 0 OR p_max > 99999.
    MESSAGE e001(0k) WITH 'Max Records must be between 1 and 99999.'.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& FORM: fetch_data
*&---------------------------------------------------------------------*
*& Fetches data from VBAK, VBAP, KNA1 and populates gt_sales_data
*&---------------------------------------------------------------------*
FORM fetch_data.

  " Step 1: Fetch Sales Order Headers matching selection criteria
  SELECT vbeln erdat auart kunnr netwr waerk
    FROM vbak
    INTO TABLE gt_vbak
    UP TO p_max ROWS
    WHERE erdat IN s_erdat
      AND auart IN s_auart
      AND kunnr IN s_kunnr.

  IF sy-subrc <> 0 OR gt_vbak IS INITIAL.
    RETURN.
  ENDIF.

  " Step 2: Bulk-fetch all Customer names for found customers
  "          Using HASHED TABLE for O(1) lookup
  SELECT kunnr name1
    FROM kna1
    INTO TABLE gt_kna1
    FOR ALL ENTRIES IN gt_vbak
    WHERE kunnr = gt_vbak-kunnr.

  " Step 3: Collect all order numbers for bulk item fetch
  DATA lt_vbeln TYPE TABLE OF vbeln_va.
  DATA lv_vbeln TYPE vbeln_va.

  LOOP AT gt_vbak INTO gs_vbak.
    lv_vbeln = gs_vbak-vbeln.
    APPEND lv_vbeln TO lt_vbeln.
  ENDLOOP.

  " Step 4: Bulk-fetch all items for all orders (single SELECT – no nested loop)
  SELECT vbeln posnr matnr arktx kwmeng meins netpr
    FROM vbap
    INTO TABLE gt_vbap
    FOR ALL ENTRIES IN gt_vbak
    WHERE vbeln = gt_vbak-vbeln.

  " Step 5: Sort tables for efficient BINARY SEARCH reads
  SORT gt_vbak BY vbeln.
  SORT gt_vbap BY vbeln posnr.

  " Step 6: Merge header + item + customer into flat output table
  LOOP AT gt_vbap INTO gs_vbap.

    " Read header for this item
    READ TABLE gt_vbak INTO gs_vbak
      WITH KEY vbeln = gs_vbap-vbeln BINARY SEARCH.
    IF sy-subrc <> 0.
      CONTINUE.
    ENDIF.

    " Read customer name from hashed table
    READ TABLE gt_kna1 INTO gs_kna1
      WITH TABLE KEY kunnr = gs_vbak-kunnr.

    " Populate output structure
    CLEAR gs_sales_data.
    gs_sales_data-vbeln  = gs_vbak-vbeln.
    gs_sales_data-erdat  = gs_vbak-erdat.
    gs_sales_data-auart  = gs_vbak-auart.
    gs_sales_data-kunnr  = gs_vbak-kunnr.
    gs_sales_data-name1  = gs_kna1-name1.
    gs_sales_data-posnr  = gs_vbap-posnr.
    gs_sales_data-matnr  = gs_vbap-matnr.
    gs_sales_data-arktx  = gs_vbap-arktx.
    gs_sales_data-kwmeng = gs_vbap-kwmeng.
    gs_sales_data-meins  = gs_vbap-meins.
    gs_sales_data-netpr  = gs_vbap-netpr.
    gs_sales_data-netwr  = gs_vbak-netwr.
    gs_sales_data-waerk  = gs_vbak-waerk.

    APPEND gs_sales_data TO gt_sales_data.

  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*& FORM: build_fieldcat
*&---------------------------------------------------------------------*
*& Builds the ALV field catalog – defines column labels and properties
*&---------------------------------------------------------------------*
FORM build_fieldcat.

  DEFINE add_col.
    CLEAR gs_fieldcat.
    gs_fieldcat-fieldname   = &1.
    gs_fieldcat-tabname     = 'GT_SALES_DATA'.
    gs_fieldcat-seltext_l   = &2.
    gs_fieldcat-seltext_m   = &3.
    gs_fieldcat-seltext_s   = &4.
    gs_fieldcat-outputlen   = &5.
    gs_fieldcat-just        = &6.
    APPEND gs_fieldcat TO gt_fieldcat.
  END-OF-DEFINITION.

  "          FIELDNAME   LONG LABEL          MED LABEL    SHORT    LEN  JUST
  add_col    'VBELN'     'Sales Order'        'Sales Ord'  'SO'      10   'C'.
  add_col    'ERDAT'     'Created On'         'Created'    'Date'    10   'C'.
  add_col    'AUART'     'Order Type'         'Ord.Type'   'Type'     4   'C'.
  add_col    'KUNNR'     'Customer No.'       'Cust.No.'   'Cust'    10   'C'.
  add_col    'NAME1'     'Customer Name'      'Cust.Name'  'Name'    35   'L'.
  add_col    'POSNR'     'Item'               'Item'       'Itm'      6   'R'.
  add_col    'MATNR'     'Material'           'Material'   'Mat'     18   'C'.
  add_col    'ARKTX'     'Item Description'   'Descript.'  'Desc'    40   'L'.
  add_col    'KWMENG'    'Order Quantity'      'Quantity'   'Qty'     13   'R'.
  add_col    'MEINS'     'Unit of Measure'    'UoM'        'UoM'      5   'C'.
  add_col    'NETPR'     'Net Price'          'Net Price'  'Price'   15   'R'.
  add_col    'NETWR'     'Net Order Value'    'Net Value'  'Value'   15   'R'.
  add_col    'WAERK'     'Currency'           'Curr.'      'Cur'      5   'C'.

  " Enable totals (SUM) for quantity and value columns
  LOOP AT gt_fieldcat INTO gs_fieldcat
    WHERE fieldname = 'KWMENG'
       OR fieldname = 'NETPR'
       OR fieldname = 'NETWR'.
    gs_fieldcat-do_sum = 'X'.
    MODIFY gt_fieldcat FROM gs_fieldcat.
  ENDLOOP.

  " Mark currency reference for NETWR and NETPR fields
  LOOP AT gt_fieldcat INTO gs_fieldcat
    WHERE fieldname = 'NETWR'
       OR fieldname = 'NETPR'.
    gs_fieldcat-cfieldname = 'WAERK'.
    MODIFY gt_fieldcat FROM gs_fieldcat.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*& FORM: set_layout
*&---------------------------------------------------------------------*
*& Sets the ALV grid layout properties
*&---------------------------------------------------------------------*
FORM set_layout.

  gs_layout-zebra             = 'X'.  " Alternating row colors
  gs_layout-colwidth_optimize = 'X'.  " Auto-fit column width
  gs_layout-no_input          = 'X'.  " Read-only (no cell editing)
  gs_layout-totals_text       = 'Grand Total'.
  gs_layout-get_selinfos      = ' '.  " Hide selection info on top

  " Set report variant for layout saving
  gs_variant-report = sy-repid.

  " Set ALV title
  gv_title = 'Customer Sales Order Report'.

ENDFORM.

*&---------------------------------------------------------------------*
*& FORM: display_alv
*&---------------------------------------------------------------------*
*& Calls the standard REUSE_ALV_GRID_DISPLAY function module
*&---------------------------------------------------------------------*
FORM display_alv.

  CALL FUNCTION 'REUSE_ALV_GRID_DISPLAY'
    EXPORTING
      i_callback_program       = sy-repid
      i_callback_top_of_page   = 'TOP_OF_PAGE'
      it_fieldcat              = gt_fieldcat
      is_layout                = gs_layout
      i_save                   = 'A'       " A = User + Global layout save
      is_variant               = gs_variant
      i_grid_title             = gv_title
    TABLES
      t_outtab                 = gt_sales_data
    EXCEPTIONS
      program_error            = 1
      OTHERS                   = 2.

  IF sy-subrc <> 0.
    MESSAGE ID sy-msgid TYPE sy-msgty NUMBER sy-msgno
            WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& FORM: top_of_page
*&---------------------------------------------------------------------*
*& Callback form for ALV header / top-of-page display
*&---------------------------------------------------------------------*
FORM top_of_page.

  DATA:
    lt_header  TYPE slis_t_listheader,
    ls_header  TYPE slis_listheader,
    lv_count   TYPE i,
    lv_count_c TYPE char10.

  DESCRIBE TABLE gt_sales_data LINES lv_count.
  lv_count_c = lv_count.
  CONDENSE lv_count_c.

  " Report title line
  CLEAR ls_header.
  ls_header-typ  = 'H'.                          " H = Heading (bold)
  ls_header-info = 'Customer Sales Order Report'.
  APPEND ls_header TO lt_header.

  " Separator
  CLEAR ls_header.
  ls_header-typ  = 'S'.                          " S = Selection info
  ls_header-key  = 'Report Run By :'.
  ls_header-info = sy-uname.
  APPEND ls_header TO lt_header.

  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Run Date/Time :'.
  WRITE sy-datum TO ls_header-info.
  CONCATENATE ls_header-info ' ' sy-uzeit INTO ls_header-info SEPARATED BY space.
  APPEND ls_header TO lt_header.

  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Total Records :'.
  ls_header-info = lv_count_c.
  APPEND ls_header TO lt_header.

  CALL FUNCTION 'REUSE_ALV_COMMENTARY_WRITE'
    EXPORTING
      it_list_commentary = lt_header.

ENDFORM.

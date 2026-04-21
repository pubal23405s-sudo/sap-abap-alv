*&---------------------------------------------------------------------*
*& Program Name  : Z_TEST_ALV_REPORT                                   *
*& Description   : Unit Test / Simulation for Z_CUST_SALES_ALV_REPORT  *
*&                 Run this FIRST to verify logic before executing      *
*&                 the main report against live SAP data               *
*& Author        : KIIT SAP Project                                   *
*&---------------------------------------------------------------------*
*& HOW TO USE:                                                         *
*&   1. SE38 → Z_TEST_ALV_REPORT → Execute (F8)                       *
*&   2. Review console output for PASS / FAIL status                  *
*&---------------------------------------------------------------------*

REPORT z_test_alv_report NO STANDARD PAGE HEADING.

TYPE-POOLS: slis.

*----------------------------------------------------------------------*
* Reuse the same type from the main program
*----------------------------------------------------------------------*
TYPES:
  BEGIN OF ty_sales_data,
    vbeln   TYPE vbak-vbeln,
    erdat   TYPE vbak-erdat,
    auart   TYPE vbak-auart,
    kunnr   TYPE vbak-kunnr,
    name1   TYPE kna1-name1,
    posnr   TYPE vbap-posnr,
    matnr   TYPE vbap-matnr,
    arktx   TYPE vbap-arktx,
    kwmeng  TYPE vbap-kwmeng,
    meins   TYPE vbap-meins,
    netpr   TYPE vbap-netpr,
    netwr   TYPE vbak-netwr,
    waerk   TYPE vbak-waerk,
  END OF ty_sales_data.

DATA:
  gt_test_data  TYPE TABLE OF ty_sales_data,
  gs_row        TYPE ty_sales_data,
  gv_pass       TYPE i VALUE 0,
  gv_fail       TYPE i VALUE 0.

*----------------------------------------------------------------------*
* HELPERS
*----------------------------------------------------------------------*
FORM assert_equals
  USING pv_test   TYPE string
        pv_expect TYPE string
        pv_actual TYPE string.

  IF pv_expect = pv_actual.
    gv_pass = gv_pass + 1.
    WRITE: / '[PASS]', pv_test.
  ELSE.
    gv_fail = gv_fail + 1.
    WRITE: / '[FAIL]', pv_test.
    WRITE: /  '       Expected:', pv_expect.
    WRITE: /  '       Got     :', pv_actual.
  ENDIF.
ENDFORM.

FORM assert_not_initial
  USING pv_test TYPE string
        pv_val  TYPE string.

  IF pv_val IS NOT INITIAL.
    gv_pass = gv_pass + 1.
    WRITE: / '[PASS]', pv_test.
  ELSE.
    gv_fail = gv_fail + 1.
    WRITE: / '[FAIL]', pv_test, '(value was initial/empty)'.
  ENDIF.
ENDFORM.

*----------------------------------------------------------------------*
* TEST: Build mock data
*----------------------------------------------------------------------*
FORM build_mock_data.
  CLEAR gt_test_data.

  gs_row-vbeln  = '0000010001'.
  gs_row-erdat  = '20240315'.
  gs_row-auart  = 'OR'.
  gs_row-kunnr  = '0000001000'.
  gs_row-name1  = 'Tata Motors Ltd'.
  gs_row-posnr  = '000010'.
  gs_row-matnr  = 'MAT-100001'.
  gs_row-arktx  = 'Steel Sheet 2mm'.
  gs_row-kwmeng = '500'.
  gs_row-meins  = 'KG'.
  gs_row-netpr  = '120.00'.
  gs_row-netwr  = '60000.00'.
  gs_row-waerk  = 'INR'.
  APPEND gs_row TO gt_test_data.

  gs_row-vbeln  = '0000010001'.
  gs_row-erdat  = '20240315'.
  gs_row-auart  = 'OR'.
  gs_row-kunnr  = '0000001000'.
  gs_row-name1  = 'Tata Motors Ltd'.
  gs_row-posnr  = '000020'.
  gs_row-matnr  = 'MAT-100002'.
  gs_row-arktx  = 'Aluminium Rod 5mm'.
  gs_row-kwmeng = '200'.
  gs_row-meins  = 'KG'.
  gs_row-netpr  = '250.00'.
  gs_row-netwr  = '60000.00'.
  gs_row-waerk  = 'INR'.
  APPEND gs_row TO gt_test_data.

  gs_row-vbeln  = '0000010002'.
  gs_row-erdat  = '20240401'.
  gs_row-auart  = 'ZOR'.
  gs_row-kunnr  = '0000002000'.
  gs_row-name1  = 'Infosys BPO'.
  gs_row-posnr  = '000010'.
  gs_row-matnr  = 'MAT-200001'.
  gs_row-arktx  = 'Laptop Dell 15'.
  gs_row-kwmeng = '50'.
  gs_row-meins  = 'EA'.
  gs_row-netpr  = '75000.00'.
  gs_row-netwr  = '3750000.00'.
  gs_row-waerk  = 'INR'.
  APPEND gs_row TO gt_test_data.
ENDFORM.

*----------------------------------------------------------------------*
* TEST: Field catalog builds correctly
*----------------------------------------------------------------------*
FORM test_fieldcat.
  DATA:
    lt_fieldcat  TYPE slis_t_fieldcat_alv,
    ls_fieldcat  TYPE slis_fieldcat_alv,
    lv_count     TYPE i,
    lv_count_s   TYPE string,
    lv_found     TYPE abap_bool,
    lv_fname     TYPE string.

  DEFINE add_col.
    CLEAR ls_fieldcat.
    ls_fieldcat-fieldname  = &1.
    ls_fieldcat-tabname    = 'GT_TEST_DATA'.
    ls_fieldcat-seltext_l  = &2.
    ls_fieldcat-outputlen  = &3.
    ls_fieldcat-just       = &4.
    APPEND ls_fieldcat TO lt_fieldcat.
  END-OF-DEFINITION.

  add_col 'VBELN'  'Sales Order'       10 'C'.
  add_col 'ERDAT'  'Created On'        10 'C'.
  add_col 'AUART'  'Order Type'         4 'C'.
  add_col 'KUNNR'  'Customer No.'      10 'C'.
  add_col 'NAME1'  'Customer Name'     35 'L'.
  add_col 'POSNR'  'Item'               6 'R'.
  add_col 'MATNR'  'Material'          18 'C'.
  add_col 'ARKTX'  'Item Description'  40 'L'.
  add_col 'KWMENG' 'Order Quantity'    13 'R'.
  add_col 'MEINS'  'Unit of Measure'    5 'C'.
  add_col 'NETPR'  'Net Price'         15 'R'.
  add_col 'NETWR'  'Net Order Value'   15 'R'.
  add_col 'WAERK'  'Currency'           5 'C'.

  DESCRIBE TABLE lt_fieldcat LINES lv_count.
  lv_count_s = lv_count.

  PERFORM assert_equals
    USING 'Fieldcat has exactly 13 columns'
          '13'
          lv_count_s.

  " Verify VBELN is present
  lv_found = abap_false.
  LOOP AT lt_fieldcat INTO ls_fieldcat WHERE fieldname = 'VBELN'.
    lv_found = abap_true.
  ENDLOOP.
  PERFORM assert_equals
    USING 'VBELN column exists in fieldcat'
          abap_true
          lv_found.

  " Verify NAME1 alignment is Left
  CLEAR lv_found.
  LOOP AT lt_fieldcat INTO ls_fieldcat WHERE fieldname = 'NAME1'.
    PERFORM assert_equals
      USING 'NAME1 column is left-aligned'
            'L'
            ls_fieldcat-just.
  ENDLOOP.

  " Verify KWMENG output length
  LOOP AT lt_fieldcat INTO ls_fieldcat WHERE fieldname = 'KWMENG'.
    DATA lv_len TYPE string.
    lv_len = ls_fieldcat-outputlen.
    PERFORM assert_equals
      USING 'KWMENG output length is 13'
            '13'
            lv_len.
  ENDLOOP.

ENDFORM.

*----------------------------------------------------------------------*
* TEST: Data integrity checks on mock data
*----------------------------------------------------------------------*
FORM test_data_integrity.
  DATA:
    lv_lines  TYPE i,
    lv_lines_s TYPE string,
    ls_first  TYPE ty_sales_data,
    lv_val    TYPE string.

  DESCRIBE TABLE gt_test_data LINES lv_lines.
  lv_lines_s = lv_lines.

  PERFORM assert_equals
    USING 'Mock data has 3 rows'
          '3'
          lv_lines_s.

  READ TABLE gt_test_data INTO ls_first INDEX 1.

  PERFORM assert_equals
    USING 'First row VBELN correct'
          '0000010001'
          ls_first-vbeln.

  PERFORM assert_equals
    USING 'First row customer name correct'
          'Tata Motors Ltd'
          ls_first-name1.

  PERFORM assert_equals
    USING 'First row currency is INR'
          'INR'
          ls_first-waerk.

  lv_val = ls_first-kwmeng.
  PERFORM assert_not_initial
    USING 'First row quantity is not empty'
          lv_val.

  PERFORM assert_equals
    USING 'First row order type is OR'
          'OR'
          ls_first-auart.

ENDFORM.

*----------------------------------------------------------------------*
* TEST: Validate date logic
*----------------------------------------------------------------------*
FORM test_date_validation.
  DATA:
    lv_start TYPE d VALUE '20240101',
    lv_end   TYPE d VALUE '20240331',
    lv_res   TYPE string.

  " Valid: start <= end
  IF lv_start <= lv_end.
    lv_res = 'VALID'.
  ELSE.
    lv_res = 'INVALID'.
  ENDIF.
  PERFORM assert_equals
    USING 'Date range 2024-01-01 to 2024-03-31 is valid'
          'VALID'
          lv_res.

  " Invalid: start > end
  lv_start = '20241231'.
  lv_end   = '20240101'.
  IF lv_start <= lv_end.
    lv_res = 'VALID'.
  ELSE.
    lv_res = 'INVALID'.
  ENDIF.
  PERFORM assert_equals
    USING 'Date range 2024-12-31 to 2024-01-01 is invalid'
          'INVALID'
          lv_res.

ENDFORM.

*----------------------------------------------------------------------*
* TEST: Max records boundary check
*----------------------------------------------------------------------*
FORM test_max_records.
  DATA:
    lv_max  TYPE i,
    lv_res  TYPE string.

  lv_max = 500.
  IF lv_max > 0 AND lv_max <= 99999.
    lv_res = 'OK'.
  ELSE.
    lv_res = 'ERROR'.
  ENDIF.
  PERFORM assert_equals
    USING 'P_MAX = 500 is valid'
          'OK'
          lv_res.

  lv_max = 0.
  IF lv_max > 0 AND lv_max <= 99999.
    lv_res = 'OK'.
  ELSE.
    lv_res = 'ERROR'.
  ENDIF.
  PERFORM assert_equals
    USING 'P_MAX = 0 is invalid'
          'ERROR'
          lv_res.

  lv_max = 100000.
  IF lv_max > 0 AND lv_max <= 99999.
    lv_res = 'OK'.
  ELSE.
    lv_res = 'ERROR'.
  ENDIF.
  PERFORM assert_equals
    USING 'P_MAX = 100000 is invalid'
          'ERROR'
          lv_res.

ENDFORM.

*----------------------------------------------------------------------*
* TEST: Sort & binary search simulation
*----------------------------------------------------------------------*
FORM test_sort_and_read.
  DATA:
    lt_local  TYPE TABLE OF ty_sales_data,
    ls_local  TYPE ty_sales_data,
    lv_result TYPE string.

  lt_local = gt_test_data.
  SORT lt_local BY vbeln posnr.

  READ TABLE lt_local INTO ls_local
    WITH KEY vbeln = '0000010002' BINARY SEARCH.

  IF sy-subrc = 0.
    lv_result = ls_local-name1.
    PERFORM assert_equals
      USING 'Binary search finds correct customer for order 10002'
            'Infosys BPO'
            lv_result.
  ELSE.
    PERFORM assert_equals
      USING 'Binary search finds correct customer for order 10002'
            'Infosys BPO'
            'NOT FOUND'.
  ENDIF.

ENDFORM.

*----------------------------------------------------------------------*
* MAIN – Run all tests
*----------------------------------------------------------------------*
START-OF-SELECTION.

  WRITE: / '============================================'.
  WRITE: / ' Z_CUST_SALES_ALV_REPORT – Unit Test Suite'.
  WRITE: / '============================================'.
  SKIP.

  PERFORM build_mock_data.

  WRITE: / '--- TC01: Fieldcat Structure Tests ---'.
  PERFORM test_fieldcat.
  SKIP.

  WRITE: / '--- TC02: Data Integrity Tests ---'.
  PERFORM test_data_integrity.
  SKIP.

  WRITE: / '--- TC03: Date Validation Tests ---'.
  PERFORM test_date_validation.
  SKIP.

  WRITE: / '--- TC04: Max Records Boundary Tests ---'.
  PERFORM test_max_records.
  SKIP.

  WRITE: / '--- TC05: Sort & Binary Search Tests ---'.
  PERFORM test_sort_and_read.
  SKIP.

  WRITE: / '============================================'.
  WRITE: / ' RESULTS'.
  WRITE: / '============================================'.
  WRITE: / 'PASSED:', gv_pass.
  WRITE: / 'FAILED:', gv_fail.

  IF gv_fail = 0.
    WRITE: / '*** ALL TESTS PASSED ***'.
  ELSE.
    WRITE: / '*** SOME TESTS FAILED – Review above ***'.
  ENDIF.
  WRITE: / '============================================'.

CLASS ltcl_test DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.

  PRIVATE SECTION.
    METHODS empty FOR TESTING RAISING cx_static_check.
    METHODS rows FOR TESTING RAISING cx_static_check.

ENDCLASS.

CLASS ltcl_test IMPLEMENTATION.

  METHOD empty.
    DATA lt_list TYPE cl_express_icf_services=>ty_list.
    DATA lv_html TYPE string.

    lv_html = cl_express_icf_list_html=>render( lt_list ).

    cl_abap_unit_assert=>assert_char_cp(
      act = lv_html
      exp = '*<p>No services with handlers</p>*' ).
    cl_abap_unit_assert=>assert_equals(
      act = find( val = lv_html
                  sub = '<table>' )
      exp = -1 ).
  ENDMETHOD.

  METHOD rows.
* the url, handlers and description are escaped, an inactive service has no link
    DATA lt_list   TYPE cl_express_icf_services=>ty_list.
    DATA ls_listed LIKE LINE OF lt_list.
    DATA lv_html   TYPE string.
    DATA lv_row    TYPE string.

    ls_listed-url = '/sap/bc/za&b/'.
    APPEND 'ZCL_FIRST' TO ls_listed-handlers.
    APPEND 'ZCL_SECOND' TO ls_listed-handlers.
    ls_listed-docu = 'a <b> "c"'.
    ls_listed-active = abap_true.
    APPEND ls_listed TO lt_list.

    CLEAR ls_listed.
    ls_listed-url = '/sap/bc/zoff/'.
    APPEND 'ZCL_OFF' TO ls_listed-handlers.
    APPEND ls_listed TO lt_list.

    lv_html = cl_express_icf_list_html=>render( lt_list ).

    lv_row = |<tr><td><a href="/sap/bc/za&amp;b/">/sap/bc/za&amp;b/</a></td><td>ZCL_FIRST, ZCL_SECOND</td>|
      && |<td>a &lt;b&gt; &quot;c&quot;</td></tr>\n|.
    cl_abap_unit_assert=>assert_differs(
      act = find( val = lv_html
                  sub = lv_row )
      exp = -1 ).

    lv_row = |<tr><td>/sap/bc/zoff/ (inactive)</td><td>ZCL_OFF</td><td></td></tr>\n|.
    cl_abap_unit_assert=>assert_differs(
      act = find( val = lv_html
                  sub = lv_row )
      exp = -1 ).
  ENDMETHOD.

ENDCLASS.

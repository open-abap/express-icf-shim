CLASS cl_express_icf_list_html DEFINITION PUBLIC FINAL CREATE PUBLIC.
* the HTML page that lists the services of the ICF service tree, with links to the active ones
  PUBLIC SECTION.
    CLASS-METHODS render
      IMPORTING
        it_list        TYPE cl_express_icf_services=>ty_list
      RETURNING
        VALUE(rv_html) TYPE string.
ENDCLASS.

CLASS cl_express_icf_list_html IMPLEMENTATION.

  METHOD render.
    DATA ls_listed   LIKE LINE OF it_list.
    DATA lv_url      TYPE string.
    DATA lv_handlers TYPE string.

    rv_html = |<!DOCTYPE html>\n<html>\n<head>\n<meta charset="utf-8">\n<title>ICF services</title>\n|
      && |<style>\n|
      && |body \{ font-family: sans-serif; \}\n|
      && |th \{ text-align: left; \}\n|
      && |td:nth-child(2) \{ font-family: monospace; \}\n|
      && |</style>\n|
      && |</head>\n<body>\n|
      && |<h1>ICF services</h1>\n|.
    IF it_list IS INITIAL.
      rv_html = rv_html && |<p>No services with handlers</p>\n|.
    ELSE.
      rv_html = rv_html && |<table>\n<tr><th>Service</th><th>Handlers</th><th>Description</th></tr>\n|.
      LOOP AT it_list INTO ls_listed.
        lv_url = cl_http_utility=>escape_html( ls_listed-url ).
        IF ls_listed-active = abap_true.
          lv_url = |<a href="{ lv_url }">{ lv_url }</a>|.
        ELSE.
          lv_url = |{ lv_url } (inactive)|.
        ENDIF.
        lv_handlers = concat_lines_of( table = ls_listed-handlers
                                       sep   = `, ` ).
        rv_html = rv_html && |<tr><td>{ lv_url }</td><td>{ cl_http_utility=>escape_html( lv_handlers )
          }</td><td>{ cl_http_utility=>escape_html( ls_listed-docu ) }</td></tr>\n|.
      ENDLOOP.
      rv_html = rv_html && |</table>\n|.
    ENDIF.
    rv_html = rv_html && |</body>\n</html>\n|.
  ENDMETHOD.

ENDCLASS.

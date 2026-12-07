CLASS zcl_http_pass DEFINITION PUBLIC.
* appends "pass;" to the response, and lets the next handler run
  PUBLIC SECTION.
    INTERFACES if_http_extension.
ENDCLASS.

CLASS zcl_http_pass IMPLEMENTATION.

  METHOD if_http_extension~handle_request.
    server->response->set_cdata( server->response->get_cdata( ) && 'pass;' ).
    if_http_extension~flow_rc = if_http_extension=>co_flow_ok_others_opt.
  ENDMETHOD.

ENDCLASS.

CLASS zcl_http_session DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_http_extension.
  PRIVATE SECTION.
    DATA mv_count TYPE i.
ENDCLASS.

CLASS zcl_http_session IMPLEMENTATION.

  METHOD if_http_extension~handle_request.
* counts the requests this instance handled: in a stateful session the same
* instance handles every request of the session
    DATA lv_path  TYPE string.
    DATA lv_count TYPE i.

    lv_path = server->request->get_header_field( '~path_info' ).
    CASE lv_path.
      WHEN '/start'.
        server->set_session_stateful( stateful = if_http_server=>co_enabled ).
      WHEN '/end'.
        server->set_session_stateful( stateful = if_http_server=>co_disabled ).
      WHEN '/path'.
        server->set_session_stateful(
          stateful = if_http_server=>co_enabled
          path     = '/zsession/path' ).
    ENDCASE.

* read, wait, write: two requests of one session that ran at the same time
* would both read the same count
    lv_count = mv_count.
    IF lv_path = '/slow'.
      WRITE '@KERNEL await new Promise(r => setTimeout(r, 50));'.
    ENDIF.
    mv_count = lv_count + 1.

    server->response->set_content_type( 'text/plain' ).
    server->response->set_cdata( |{ mv_count }| ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

ENDCLASS.

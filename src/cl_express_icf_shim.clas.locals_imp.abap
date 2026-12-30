CLASS lcl_server DEFINITION.
  PUBLIC SECTION.
    INTERFACES if_http_server.

    ALIASES request FOR if_http_server~request.
    ALIASES response FOR if_http_server~response.

* what the handlers asked for with set_session_stateful( ), called is
* abap_false when they did not call it
    TYPES: BEGIN OF ty_session_request,
             called   TYPE abap_bool,
             stateful TYPE i,
             path     TYPE string,
           END OF ty_session_request.

    METHODS get_session_request
      RETURNING
        VALUE(rs_request) TYPE ty_session_request.
  PRIVATE SECTION.
    DATA ms_session_request TYPE ty_session_request.
ENDCLASS.

CLASS lcl_server IMPLEMENTATION.

  METHOD if_http_server~validate_xsrf_token.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~unescape_url.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~set_session_stateful_via_url.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~set_page.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~set_compression.
    if_http_server~response->set_compression( options ).
  ENDMETHOD.

  METHOD if_http_server~send_page.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~get_xsrf_token.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~get_location_exception.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~get_location.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~get_last_error.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~get_extension_url.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~get_extension_info.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~escape_url.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~escape_html.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~encode_base64.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~enable_foreign_session_access.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~decode_base64.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~create_rel_url.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~create_abs_url.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~append_field_url.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~logoff.
    ASSERT 1 = 'todo'.
  ENDMETHOD.

  METHOD if_http_server~set_session_stateful.
* recorded here, the shim keeps or ends the session after the handlers ran
    ms_session_request-called = abap_true.
    ms_session_request-stateful = stateful.
    ms_session_request-path = path.
  ENDMETHOD.

  METHOD get_session_request.
    rs_request = ms_session_request.
  ENDMETHOD.

ENDCLASS.
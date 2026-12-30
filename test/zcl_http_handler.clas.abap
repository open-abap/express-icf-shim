CLASS zcl_http_handler DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_http_extension.
  PRIVATE SECTION.
    METHODS test1 IMPORTING server TYPE REF TO if_http_server.
    METHODS test2 IMPORTING server TYPE REF TO if_http_server.
    METHODS test3 IMPORTING server TYPE REF TO if_http_server.
    METHODS test4 IMPORTING server TYPE REF TO if_http_server.
    METHODS test5 IMPORTING server TYPE REF TO if_http_server.
    METHODS test6 IMPORTING server TYPE REF TO if_http_server.
    METHODS test7 IMPORTING server TYPE REF TO if_http_server.
    METHODS test8 IMPORTING server TYPE REF TO if_http_server.
    METHODS test9 IMPORTING server TYPE REF TO if_http_server.
    METHODS test10 IMPORTING server TYPE REF TO if_http_server.
    METHODS test11 IMPORTING server TYPE REF TO if_http_server.
ENDCLASS.

CLASS zcl_http_handler IMPLEMENTATION.

  METHOD if_http_extension~handle_request.
    DATA lv_path TYPE string.
    lv_path = server->request->get_header_field( '~path' ).
    CASE lv_path.
      WHEN '/ztestabap'.
        test1( server ).
      WHEN '/ztestabap/test2'.
        test2( server ).
      WHEN '/ztestabap/test3'.
        test3( server ).
      WHEN '/ztestabap/test4'.
        test4( server ).
      WHEN '/ztestabap/test5'.
        test5( server ).
      WHEN '/ztestabap/test6'.
        test6( server ).
      WHEN '/ztestabap/test7'.
        test7( server ).
      WHEN '/ztestabap/test8'.
        test8( server ).
      WHEN '/ztestabap/test9'.
        test9( server ).
      WHEN '/ztestabap/test10'.
        test10( server ).
      WHEN '/ztestabap/test11'.
        test11( server ).
      WHEN OTHERS.
        server->response->set_content_type( 'text/plain' ).
        server->response->set_cdata( 'unknown path' ).
        server->response->set_status(
          code   = 200
          reason = 'Success' ).
    ENDCASE.
  ENDMETHOD.

  METHOD test1.
    DATA lv_path      TYPE string.
    DATA lv_path_info TYPE string.
    DATA lv_method    TYPE string.
    DATA lv_request_method TYPE string.
    lv_path = server->request->get_header_field( '~path' ).
    lv_path_info = server->request->get_header_field( '~path_info' ).
    lv_method = server->request->get_method( ).
    lv_request_method = server->request->get_header_field( '~request_method' ).
    server->response->set_content_type( 'text/plain' ).
    server->response->set_cdata( 'boo, path:' && lv_path &&
      ', method:' && lv_method &&
      ', request_method:' && lv_request_method &&
      ', info:' && lv_path_info ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test2.
    DATA lv_path_info TYPE string.
    lv_path_info = server->request->get_header_field( '~path_info' ).
    server->response->set_header_field(
      name  = 'content-type'
      value = 'text/html' ).
    server->response->set_cdata( |<b>hello { lv_path_info }<b>| ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test3.
    server->response->set_header_field(
      name  = 'cache-control'
      value = 'no-store' ).
    server->response->set_cdata( 'foo' ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test4.
    DATA lv_request_uri TYPE string.
    lv_request_uri = server->request->get_header_field( '~request_uri' ).
    server->response->set_header_field(
      name  = 'content-type'
      value = 'text/plain' ).
    server->response->set_cdata( lv_request_uri ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test5.
    DATA lv_path_te TYPE string.

    lv_path_te = server->request->get_header_field( '~path_translated_expanded' ).
    server->response->set_header_field(
      name  = 'content-type'
      value = 'text/plain' ).
    server->response->set_cdata( lv_path_te ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test6.
    DATA lv_query_string TYPE string.

    lv_query_string = server->request->get_header_field( '~query_string' ).
    server->response->set_header_field(
      name  = 'content-type'
      value = 'text/plain' ).
    server->response->set_cdata( lv_query_string ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test7.
    DATA lt_fields TYPE tihttpnvp.
    DATA ls_field  LIKE LINE OF lt_fields.
    DATA lv_text   TYPE string.

    server->request->get_form_fields( CHANGING fields = lt_fields ).
    LOOP AT lt_fields INTO ls_field.
      lv_text = |{ lv_text }{ ls_field-name }={ ls_field-value }\n|.
    ENDLOOP.

    server->request->get_form_fields_cs( CHANGING fields = lt_fields ).
    LOOP AT lt_fields INTO ls_field.
      lv_text = |{ lv_text }{ ls_field-name }={ ls_field-value }\n|.
    ENDLOOP.

    server->response->set_header_field(
      name  = 'content-type'
      value = 'text/plain' ).
    server->response->set_cdata( lv_text ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test9.
    DATA lt_fields TYPE tihttpnvp.
    DATA ls_field  LIKE LINE OF lt_fields.
    DATA lv_text   TYPE string.

    server->request->get_form_fields_cs( CHANGING fields = lt_fields ).
    LOOP AT lt_fields INTO ls_field.
      lv_text = |{ lv_text }{ ls_field-name }={ ls_field-value }\n|.
    ENDLOOP.
    lv_text = |{ lv_text }get_form_field:{ server->request->get_form_field( 'name' ) }|.

    server->response->set_header_field(
      name  = 'content-type'
      value = 'text/plain' ).
    server->response->set_cdata( lv_text ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test10.
* the method, and all the header fields the handler can see
    DATA lt_fields TYPE tihttpnvp.
    DATA ls_field  LIKE LINE OF lt_fields.
    DATA lv_text   TYPE string.

    lv_text = |get_method={ server->request->get_method( ) }\n|.
    server->request->get_header_fields( CHANGING fields = lt_fields ).
    LOOP AT lt_fields INTO ls_field.
      lv_text = |{ lv_text }{ ls_field-name }={ ls_field-value }\n|.
    ENDLOOP.

    server->response->set_content_type( 'text/plain' ).
    server->response->set_cdata( lv_text ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test11.
* the query string says how the response is made
    DATA lv_type  TYPE string.
    DATA lv_value TYPE string.
    DATA lv_body  TYPE string.

    lv_type = server->request->get_form_field( 'type' ).
    IF lv_type IS INITIAL.
      lv_type = 'text/javascript; charset=utf-8'.
    ENDIF.
    server->response->set_content_type( lv_type ).

    CASE server->request->get_form_field( 'call' ).
      WHEN 'none'.
        server->response->set_compression( options = 0 ).
      WHEN 'all'.
        server->response->set_compression( options = 1 ).
      WHEN 'server'.
        server->set_compression( ).
      WHEN 'default'.
        server->response->set_compression( ).
    ENDCASE.

    lv_value = server->request->get_form_field( 'vary' ).
    IF lv_value IS NOT INITIAL.
      server->response->set_header_field(
        name  = 'Vary'
        value = lv_value ).
    ENDIF.
    lv_value = server->request->get_form_field( 'encoding' ).
    IF lv_value IS NOT INITIAL.
      server->response->set_header_field(
        name  = 'Content-Encoding'
        value = lv_value ).
    ENDIF.
    server->response->set_header_field(
      name  = 'ETag'
      value = '"abc"' ).

    lv_body = 'x'.
    IF server->request->get_form_field( 'small' ) IS INITIAL.
      lv_body = repeat(
        val = 'hello world '
        occ = 500 ).
    ENDIF.
    server->response->set_cdata( lv_body ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

  METHOD test8.
    server->response->set_cdata( |hello| ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.
ENDCLASS.

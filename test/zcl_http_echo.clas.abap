CLASS zcl_http_echo DEFINITION PUBLIC.
* appends the script name and path info to the response
  PUBLIC SECTION.
    INTERFACES if_http_extension.
ENDCLASS.

CLASS zcl_http_echo IMPLEMENTATION.

  METHOD if_http_extension~handle_request.
    DATA lv_script_name TYPE string.
    DATA lv_path_info   TYPE string.
    lv_script_name = server->request->get_header_field( '~script_name' ).
    lv_path_info = server->request->get_header_field( '~path_info' ).
    server->response->set_content_type( 'text/plain' ).
    server->response->set_cdata( server->response->get_cdata( ) &&
      |script:{ lv_script_name } info:{ lv_path_info };| ).
    server->response->set_status(
      code   = 200
      reason = 'Success' ).
  ENDMETHOD.

ENDCLASS.

CLASS cl_express_icf_shim DEFINITION PUBLIC.
  PUBLIC SECTION.
    CLASS-METHODS run
      IMPORTING
        res  TYPE any
        req  TYPE any
        base TYPE string OPTIONAL.
  PRIVATE SECTION.
    CLASS-METHODS list_services
      IMPORTING
        res TYPE any.
    CLASS-METHODS new_server
      RETURNING
        VALUE(ri_server) TYPE REF TO if_http_server.
    CLASS-METHODS call_handlers
      IMPORTING
        ii_server   TYPE REF TO if_http_server
        it_handlers TYPE cl_express_icf_services=>ty_handlers.
    CLASS-METHODS error_response
      IMPORTING
        ii_server TYPE REF TO if_http_server
        res       TYPE any
        code      TYPE i
        reason    TYPE string.
    CLASS-METHODS response
      IMPORTING
        ii_server TYPE REF TO if_http_server
        res       TYPE any ##NEEDED.
    CLASS-METHODS request
      IMPORTING
        ii_server TYPE REF TO if_http_server
        req       TYPE any ##NEEDED.
    CLASS-METHODS form_fields_from_body
      IMPORTING
        req           TYPE any
      RETURNING
        VALUE(fields) TYPE tihttpnvp ##NEEDED.
ENDCLASS.

CLASS cl_express_icf_shim IMPLEMENTATION.

  METHOD run.
* with a class given, it handles the request and the ICF service tree is not read,
* without one the handlers are found in the ICF service tree from the path of the request,
* and the root lists the services
    DATA lv_classname TYPE string.
    DATA lv_path      TYPE string.
    DATA lv_next      TYPE abap_bool.
    DATA ls_service   TYPE cl_express_icf_services=>ty_service.
    DATA lo_services  TYPE REF TO cl_express_icf_services.
    DATA li_server    TYPE REF TO if_http_server.

    WRITE '@KERNEL if (INPUT.class !== undefined) lv_classname.set(INPUT.class);'.
    IF lv_classname IS NOT INITIAL.
      APPEND to_upper( lv_classname ) TO ls_service-handlers.
      ls_service-active = abap_true.
    ELSE.
* baseUrl is the mount path of app.use(), req.path is below it
      WRITE '@KERNEL lv_path.set(INPUT.req.baseUrl + INPUT.req.path);'.
      IF lv_path = '/'.
        list_services( res ).
        RETURN.
      ENDIF.
      CREATE OBJECT lo_services.
      ls_service = lo_services->resolve( lv_path ).
    ENDIF.

    IF lv_classname IS NOT INITIAL OR base IS NOT INITIAL.
* the path info is the path without the base
      WRITE '@KERNEL lv_path.set(INPUT.req.path);'.
      ls_service-script_name = base.
      ls_service-path_info = lv_path.
      REPLACE FIRST OCCURRENCE OF base IN ls_service-path_info WITH ''.
    ENDIF.

    li_server = new_server( ).

    IF ls_service-handlers IS INITIAL.
      WRITE '@KERNEL lv_next.set(typeof INPUT.next === "function" ? "X" : "");'.
      IF lv_next = abap_true.
        WRITE '@KERNEL INPUT.next();'.
      ELSE.
        error_response(
          ii_server = li_server
          res       = res
          code      = 404
          reason    = 'Not Found' ).
      ENDIF.
      RETURN.
    ELSEIF ls_service-active = abap_false.
      error_response(
        ii_server = li_server
        res       = res
        code      = 403
        reason    = 'Forbidden' ).
      RETURN.
    ENDIF.

    request(
      ii_server = li_server
      req       = req ).
    li_server->request->set_header_field(
      name  = '~script_name'
      value = ls_service-script_name ).
    li_server->request->set_header_field(
      name  = '~script_name_expanded'
      value = ls_service-script_name ).
    li_server->request->set_header_field(
      name  = '~path_info'
      value = ls_service-path_info ).
* path_info_expanded is without alias
    li_server->request->set_header_field(
      name  = '~path_info_expanded'
      value = ls_service-path_info ).

    call_handlers(
      ii_server   = li_server
      it_handlers = ls_service-handlers ).

    response(
      ii_server = li_server
      res       = res ).
  ENDMETHOD.

  METHOD list_services.
* an HTML page that lists the services of the ICF service tree that have handlers
    DATA li_server   TYPE REF TO if_http_server.
    DATA lo_services TYPE REF TO cl_express_icf_services.

    CREATE OBJECT lo_services.
    li_server = new_server( ).
    li_server->response->set_content_type( 'text/html; charset=utf-8' ).
    li_server->response->set_cdata( cl_express_icf_list_html=>render( lo_services->list_services( ) ) ).
    li_server->response->set_status(
      code   = 200
      reason = 'OK' ).
    response(
      ii_server = li_server
      res       = res ).
  ENDMETHOD.

  METHOD new_server.
* one for each request, so requests running at the same time do not share it
    CREATE OBJECT ri_server TYPE lcl_server.
    CREATE OBJECT ri_server->request TYPE cl_http_entity.
    CREATE OBJECT ri_server->response TYPE cl_http_entity.
  ENDMETHOD.

  METHOD call_handlers.
* the next handler is only called when the one before says so in flow_rc
    DATA lv_classname TYPE string.
    DATA li_handler   TYPE REF TO if_http_extension.

    LOOP AT it_handlers INTO lv_classname.
      CREATE OBJECT li_handler TYPE (lv_classname).
      li_handler->handle_request( ii_server ).
      IF li_handler->flow_rc <> if_http_extension=>co_flow_ok_others_opt
          AND li_handler->flow_rc <> if_http_extension=>co_flow_ok_others_mand.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD error_response.
    ii_server->response->set_content_type( 'text/plain' ).
    ii_server->response->set_cdata( reason ).
    ii_server->response->set_status(
      code   = code
      reason = reason ).
    response(
      ii_server = ii_server
      res       = res ).
  ENDMETHOD.

  METHOD request.
    DATA lv_xstr   TYPE xstring.
    DATA lv_str    TYPE string.
    DATA lv_name   TYPE string.
    DATA lv_value  TYPE string.
    DATA lt_fields TYPE tihttpnvp.

* express 4 sets req.body to {} when there is no body, express 5 leaves it undefined
    WRITE '@KERNEL if (Buffer.isBuffer(INPUT.req.body)) {'.
    WRITE '@KERNEL   lv_xstr.set(INPUT.req.body.toString("hex").toUpperCase());'.
    WRITE '@KERNEL }'.
    ii_server->request->set_data( lv_xstr ).

    WRITE '@KERNEL lv_str.set(INPUT.req.method);'.
    ii_server->request->set_method( lv_str ).
    ii_server->request->set_header_field(
      name  = '~request_method'
      value = lv_str ).

    WRITE '@KERNEL for (const h in INPUT.req.headers) {'.
    WRITE '@KERNEL   lv_name.set(h);'.
    WRITE '@KERNEL   lv_value.set(INPUT.req.headers[h]);'.
    ii_server->request->set_header_field(
      name  = lv_name
      value = lv_value ).
    WRITE '@KERNEL }'.

    WRITE '@KERNEL lv_value.set(INPUT.req.url);'.
    ii_server->request->set_header_field(
      name  = '~request_uri'
      value = lv_value ).

    SPLIT lv_value AT '?' INTO lv_value lv_value.
    ii_server->request->set_header_field(
      name  = '~query_string'
      value = lv_value ).

* the fields of a posted form come first, as with the default search option
* of get_form_fields_cs, co_body_before_query_string
    lt_fields = form_fields_from_body( req ).
    APPEND LINES OF cl_http_utility=>string_to_fields( lv_value ) TO lt_fields.
    ii_server->request->set_form_fields( lt_fields ).


    WRITE '@KERNEL lv_value.set(INPUT.req.path);'.
    ii_server->request->set_header_field(
      name  = '~path'
      value = lv_value ).
    ii_server->request->set_header_field(
      name  = '~path_translated_expanded'
      value = lv_value ).

  ENDMETHOD.

  METHOD form_fields_from_body.
* a body sent as application/x-www-form-urlencoded, decoded as a form is:
* "+" is a space, and the name is unescaped as well as the value
    DATA ls_field LIKE LINE OF fields.
    DATA lv_name  TYPE string.
    DATA lv_value TYPE string.

    WRITE '@KERNEL const contentType = String(INPUT.req.headers["content-type"] || "").toLowerCase();'.
    WRITE '@KERNEL if (contentType.split(";")[0].trim() === "application/x-www-form-urlencoded"'.
    WRITE '@KERNEL     && Buffer.isBuffer(INPUT.req.body)) {'.
    WRITE '@KERNEL   for (const [n, v] of new URLSearchParams(INPUT.req.body.toString("utf8"))) {'.
    WRITE '@KERNEL     lv_name.set(n);'.
    WRITE '@KERNEL     lv_value.set(v);'.
    ls_field-name = lv_name.
    ls_field-value = lv_value.
    APPEND ls_field TO fields.
    WRITE '@KERNEL   }'.
    WRITE '@KERNEL }'.
  ENDMETHOD.

  METHOD response.
    DATA lv_code          TYPE i.
    DATA lv_xstr          TYPE xstring.
    DATA lv_content_type  TYPE string.
    DATA lt_header_fields TYPE tihttpnvp.
    DATA ls_field         LIKE LINE OF lt_header_fields.

    ii_server->response->get_status( IMPORTING code = lv_code ).
    IF lv_code IS INITIAL.
      lv_code = 200.
    ENDIF.

    lv_content_type = ii_server->response->get_content_type( ).
    IF lv_content_type IS INITIAL.
      ii_server->response->set_content_type( 'text/html' ).
    ENDIF.

    ii_server->response->get_header_fields( CHANGING fields = lt_header_fields ).
    LOOP AT lt_header_fields INTO ls_field.
      WRITE '@KERNEL INPUT.res.append(ls_field.get().name.get(), ls_field.get().value.get());'.
    ENDLOOP.

    lv_xstr = ii_server->response->get_data( ).
    WRITE '@KERNEL INPUT.res.status(lv_code.get()).send(Buffer.from(lv_xstr.get(), "hex"));'.
  ENDMETHOD.

ENDCLASS.

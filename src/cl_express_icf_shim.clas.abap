CLASS cl_express_icf_shim DEFINITION PUBLIC.
  PUBLIC SECTION.
    CLASS-METHODS run
      IMPORTING
        res  TYPE any
        req  TYPE any
        base TYPE string OPTIONAL.

  PRIVATE SECTION.
    TYPES ty_handler_refs TYPE STANDARD TABLE OF REF TO if_http_extension WITH DEFAULT KEY.
    TYPES: BEGIN OF ty_session,
             id        TYPE string,
             classes   TYPE cl_express_icf_services=>ty_handlers,
             handlers  TYPE ty_handler_refs,
             last_used TYPE int8,
           END OF ty_session.
    TYPES ty_sessions TYPE STANDARD TABLE OF ty_session WITH DEFAULT KEY.

* name of the cookie that carries the session id, as in the ICF
    CONSTANTS gc_session_cookie TYPE string VALUE 'sap-contextid'.
* a session nobody used for this many milliseconds is dropped
    CONSTANTS gc_session_timeout TYPE int8 VALUE 1800000.

* the stateful sessions: the handler instances of a session are kept, so the
* next request of the session finds the state of the one before
    CLASS-DATA gt_sessions TYPE ty_sessions.

    CLASS-METHODS run_handlers
      IMPORTING
        ii_server   TYPE REF TO if_http_server
        it_handlers TYPE cl_express_icf_services=>ty_handlers
        iv_path     TYPE string
        res         TYPE any ##NEEDED.
    CLASS-METHODS run_in_session
      IMPORTING
        ii_server   TYPE REF TO if_http_server
        it_handlers TYPE cl_express_icf_services=>ty_handlers
        iv_id       TYPE string
        iv_path     TYPE string
        res         TYPE any ##NEEDED.
    CLASS-METHODS session_id_from_cookie
      IMPORTING
        ii_server    TYPE REF TO if_http_server
      RETURNING
        VALUE(rv_id) TYPE string.
    CLASS-METHODS drop_expired_sessions.
    CLASS-METHODS list_services
      IMPORTING
        res TYPE any.
    CLASS-METHODS new_server
      RETURNING
        VALUE(ri_server) TYPE REF TO if_http_server.
    CLASS-METHODS call_handlers
      IMPORTING
        ii_server   TYPE REF TO if_http_server
        it_handlers TYPE cl_express_icf_services=>ty_handlers
      CHANGING
        ct_refs     TYPE ty_handler_refs.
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
    CLASS-METHODS compress
      IMPORTING
        ii_server TYPE REF TO if_http_server
        req       TYPE any ##NEEDED.
    CLASS-METHODS is_compressible
      IMPORTING
        iv_content_type        TYPE string
      RETURNING
        VALUE(rv_compressible) TYPE abap_bool.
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

    run_handlers(
      ii_server   = li_server
      it_handlers = ls_service-handlers
      iv_path     = ls_service-script_name
      res         = res ).

    compress(
      ii_server = li_server
      req       = req ).

    response(
      ii_server = li_server
      res       = res ).
  ENDMETHOD.

  METHOD run_handlers.
* a request with the cookie of a known session gets the handler instances of
* that session; the requests of one session run one after the other
    DATA lv_id TYPE string.

    drop_expired_sessions( ).

    lv_id = session_id_from_cookie( ii_server ).
    READ TABLE gt_sessions WITH KEY id = lv_id TRANSPORTING NO FIELDS.
    IF sy-subrc <> 0.
      run_in_session(
        ii_server   = ii_server
        it_handlers = it_handlers
        iv_id       = ''
        iv_path     = iv_path
        res         = res ).
      RETURN.
    ENDIF.

* each request of a session waits for the one before, also when that one failed
    WRITE '@KERNEL const locks = cl_express_icf_shim.SESSION_LOCKS ??= new Map();'.
    WRITE '@KERNEL const before = locks.get(lv_id.get()) ?? Promise.resolve();'.
    WRITE '@KERNEL let release;'.
    WRITE '@KERNEL const queued = before.then(() => new Promise(r => { release = r; }));'.
    WRITE '@KERNEL locks.set(lv_id.get(), queued);'.
    WRITE '@KERNEL await before;'.
    WRITE '@KERNEL try {'.
    WRITE '@KERNEL   await cl_express_icf_shim.run_in_session('.
    WRITE '@KERNEL     {ii_server, it_handlers, iv_id: lv_id, iv_path, res: INPUT.res});'.
    WRITE '@KERNEL } finally {'.
    WRITE '@KERNEL   release();'.
    WRITE '@KERNEL   if (locks.get(lv_id.get()) === queued) locks.delete(lv_id.get());'.
    WRITE '@KERNEL }'.
  ENDMETHOD.

  METHOD run_in_session.
* iv_id is the session of the cookie, initial without one
    DATA lv_id     TYPE string.
    DATA lv_now    TYPE int8.
    DATA lv_cookie TYPE string.
    DATA lv_path   TYPE string.
    DATA lt_refs   TYPE ty_handler_refs.
    DATA lo_server TYPE REF TO lcl_server.
    DATA ls_wish   TYPE lcl_server=>ty_session_request.
    DATA ls_new    TYPE ty_session.
    FIELD-SYMBOLS <ls_session> TYPE ty_session.

* the session can have been ended by the request this one waited for, and it
* belongs to the handlers that started it, a cookie sent to another service is ignored
    READ TABLE gt_sessions WITH KEY id = iv_id ASSIGNING <ls_session>.
    IF iv_id IS NOT INITIAL AND sy-subrc = 0 AND <ls_session>-classes = it_handlers.
      lv_id = iv_id.
      lt_refs = <ls_session>-handlers.
    ENDIF.

    call_handlers(
      EXPORTING
        ii_server   = ii_server
        it_handlers = it_handlers
      CHANGING
        ct_refs     = lt_refs ).

    lo_server ?= ii_server.
    ls_wish = lo_server->get_session_request( ).
    lv_path = ls_wish-path.
    IF lv_path IS INITIAL.
      lv_path = iv_path.
    ENDIF.
    IF lv_path IS INITIAL.
      lv_path = '/'.
    ENDIF.
    WRITE '@KERNEL lv_now.set(Date.now());'.

    IF lv_id IS INITIAL AND ls_wish-called = abap_true AND ls_wish-stateful = if_http_server=>co_enabled.
      TRY.
          ls_new-id = cl_system_uuid=>create_uuid_c32_static( ).
        CATCH cx_uuid_error.
* without an id there is no session, the request is answered stateless
          CLEAR ls_new-id.
      ENDTRY.
      IF ls_new-id IS NOT INITIAL.
        ls_new-classes = it_handlers.
        ls_new-handlers = lt_refs.
        ls_new-last_used = lv_now.
        APPEND ls_new TO gt_sessions.
        lv_cookie = |{ gc_session_cookie }={ ls_new-id }; Path={ lv_path }; HttpOnly|.
        WRITE '@KERNEL INPUT.res.append("set-cookie", lv_cookie.get());'.
      ENDIF.
    ELSEIF lv_id IS NOT INITIAL AND ls_wish-called = abap_true AND ls_wish-stateful = if_http_server=>co_disabled.
      DELETE gt_sessions WHERE id = lv_id.
      lv_cookie = |{ gc_session_cookie }=; Path={ lv_path }; Max-Age=0; HttpOnly|.
      WRITE '@KERNEL INPUT.res.append("set-cookie", lv_cookie.get());'.
    ELSEIF lv_id IS NOT INITIAL.
      READ TABLE gt_sessions WITH KEY id = lv_id ASSIGNING <ls_session>.
      IF sy-subrc = 0.
        <ls_session>-handlers = lt_refs.
        <ls_session>-last_used = lv_now.
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD session_id_from_cookie.
    DATA lv_header TYPE string.
    DATA lt_parts  TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    DATA lv_part   TYPE string.
    DATA lv_name   TYPE string.
    DATA lv_value  TYPE string.

    lv_header = ii_server->request->get_header_field( 'cookie' ).
    SPLIT lv_header AT ';' INTO TABLE lt_parts.
    LOOP AT lt_parts INTO lv_part.
      SPLIT lv_part AT '=' INTO lv_name lv_value.
      CONDENSE lv_name.
      IF lv_name = gc_session_cookie.
        rv_id = condense( lv_value ).
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD drop_expired_sessions.
    DATA lv_now TYPE int8.
    DATA lv_limit TYPE int8.

    WRITE '@KERNEL lv_now.set(Date.now());'.
    lv_limit = lv_now - gc_session_timeout.
    DELETE gt_sessions WHERE last_used < lv_limit.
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
    DATA lv_index     TYPE i.
    DATA li_handler   TYPE REF TO if_http_extension.

    LOOP AT it_handlers INTO lv_classname.
      lv_index = sy-tabix.
* a stateful session brings the instances of its earlier requests along
      CLEAR li_handler.
      READ TABLE ct_refs INDEX lv_index INTO li_handler.
      IF sy-subrc <> 0 OR li_handler IS INITIAL.
        CREATE OBJECT li_handler TYPE (lv_classname).
        INSERT li_handler INTO ct_refs INDEX lv_index.
      ENDIF.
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

  METHOD compress.
* gzip the body when the handler called set_compression( ) and the client accepts it
    CONSTANTS lc_in_all_cases TYPE i VALUE 1.
    DATA lo_entity   TYPE REF TO cl_http_entity.
    DATA li_response TYPE REF TO if_http_response.
    DATA lv_vary     TYPE string.
    DATA lv_etag     TYPE string.
    DATA lv_accepted TYPE abap_bool.
    DATA lv_data     TYPE xstring.
    DATA lv_gzip     TYPE xstring.

    li_response = ii_server->response.
    lo_entity ?= li_response.
    IF lo_entity->mv_compression <> lc_in_all_cases
        AND ( lo_entity->mv_compression <> if_http_entity=>co_compress_based_on_mime_type
        OR is_compressible( li_response->get_content_type( ) ) = abap_false ).
      RETURN.
    ENDIF.

    lv_data = li_response->get_data( ).
    IF lv_data IS INITIAL
        OR li_response->get_header_field( 'content-encoding' ) IS NOT INITIAL
        OR li_response->get_header_field( 'content-range' ) IS NOT INITIAL.
      RETURN.
    ENDIF.

* also when the body is sent as it is, a cache must not give one variant to all clients
    lv_vary = li_response->get_header_field( 'vary' ).
    IF lv_vary IS INITIAL.
      lv_vary = 'Accept-Encoding'.
    ELSEIF lv_vary <> '*' AND to_lower( lv_vary ) NS 'accept-encoding'.
      lv_vary = |{ lv_vary }, Accept-Encoding|.
    ENDIF.
    li_response->set_header_field(
      name  = 'vary'
      value = lv_vary ).

* a request that is not from express, eg. in a service worker, has no acceptsEncodings
    WRITE '@KERNEL lv_accepted.set(INPUT.req.acceptsEncodings?.("gzip", "identity") === "gzip" ? "X" : "");'.
    IF lv_accepted = abap_false.
      RETURN.
    ENDIF.

    WRITE '@KERNEL const zlib = await import("zlib");'.
    WRITE '@KERNEL const zipped = await new Promise((resolve, reject) => {'.
    WRITE '@KERNEL   zlib.gzip(Buffer.from(lv_data.get(), "hex"), (e, r) => e ? reject(e) : resolve(r));'.
    WRITE '@KERNEL });'.
    WRITE '@KERNEL lv_gzip.set(zipped.toString("hex").toUpperCase());'.
    IF xstrlen( lv_gzip ) >= xstrlen( lv_data ).
      RETURN.
    ENDIF.

    li_response->set_data( lv_gzip ).
    li_response->set_header_field(
      name  = 'content-encoding'
      value = 'gzip' ).

* a strong etag stands for the exact bytes, which are not those the handler set
    lv_etag = li_response->get_header_field( 'etag' ).
    IF lv_etag CP '"*'.
      li_response->set_header_field(
        name  = 'etag'
        value = |W/{ lv_etag }| ).
    ENDIF.
  ENDMETHOD.

  METHOD is_compressible.
* the types that are text, others are mostly compressed already;
* without a type the response is sent as text/html
    DATA lv_type TYPE string.
    DATA lv_rest TYPE string ##NEEDED.

    SPLIT iv_content_type AT ';' INTO lv_type lv_rest.
    lv_type = to_lower( condense( lv_type ) ).
    rv_compressible = boolc( lv_type IS INITIAL
      OR lv_type CP 'text/*'
      OR lv_type CP '*+json'
      OR lv_type CP '*+xml'
      OR lv_type = 'application/json'
      OR lv_type = 'application/javascript'
      OR lv_type = 'application/xml' ).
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

* names starting with "~" are reserved for the pseudo header fields of the ICF,
* a client must not be able to set them
    WRITE '@KERNEL for (const h in INPUT.req.headers) {'.
    WRITE '@KERNEL   if (h.startsWith("~")) continue;'.
    WRITE '@KERNEL   lv_name.set(h);'.
    WRITE '@KERNEL   lv_value.set(INPUT.req.headers[h]);'.
    ii_server->request->set_header_field(
      name  = lv_name
      value = lv_value ).
    WRITE '@KERNEL }'.

* the peer of the connection, not X-Forwarded-For, which a client can send;
* empty when the request has no socket, eg. in a service worker
    WRITE '@KERNEL lv_value.set(INPUT.req.socket?.remoteAddress ?? "");'.
    ii_server->request->set_header_field(
      name  = '~remote_addr'
      value = lv_value ).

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

CLASS ltcl_test DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
* the nodes are inserted with CL_ICF_TREE, the snapshot is read after that

  PRIVATE SECTION.
    TYPES ty_string_tt TYPE STANDARD TABLE OF string WITH DEFAULT KEY.

    METHODS own_handler FOR TESTING RAISING cx_static_check.
    METHODS inherited_handler FOR TESTING RAISING cx_static_check.
    METHODS inactive FOR TESTING RAISING cx_static_check.
    METHODS not_found FOR TESTING RAISING cx_static_check.
    METHODS no_handler_above FOR TESTING RAISING cx_static_check.
    METHODS list_services FOR TESTING RAISING cx_static_check.

    METHODS default_host
      RETURNING
        VALUE(rv_guid) TYPE icfparguid.

    METHODS insert_node
      IMPORTING
        iv_name        TYPE icfname
        iv_parguid     TYPE icfparguid
        iv_docu        TYPE string OPTIONAL
        it_handlers    TYPE ty_string_tt OPTIONAL
        iv_active      TYPE abap_bool DEFAULT abap_true
      RETURNING
        VALUE(rv_guid) TYPE icfparguid.

ENDCLASS.

CLASS ltcl_test IMPLEMENTATION.

  METHOD default_host.
    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        url                   = '/'
        hostnumber            = 0
      IMPORTING
        icfnodguid            = rv_guid
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).
    cl_abap_unit_assert=>assert_subrc( ).
  ENDMETHOD.

  METHOD insert_node.
    cl_icf_tree=>if_icf_tree~insert_node(
      EXPORTING
        icf_name                  = iv_name
        icfparguid                = iv_parguid
        icfdocu                   = iv_docu
        doculang                  = 'E'
        icfhandlst                = it_handlers
        package                   = '$TMP'
        icfserdesc                = ''
        icfactive                 = iv_active
      IMPORTING
        icfnodguid                = rv_guid
      EXCEPTIONS
        empty_icf_name            = 1
        no_new_virtual_host       = 2
        special_service_error     = 3
        parent_not_existing       = 4
        enqueue_error             = 5
        node_already_existing     = 6
        empty_docu                = 7
        doculang_not_installed    = 8
        security_info_error       = 9
        user_password_error       = 10
        password_encryption_error = 11
        invalid_url               = 12
        invalid_otr_concept       = 13
        formflg401_error          = 14
        handler_error             = 15
        transport_error           = 16
        tadir_error               = 17
        package_not_found         = 18
        wrong_application         = 19
        not_allow_application     = 20
        no_application            = 21
        invalid_icfparguid        = 22
        alt_name_invalid          = 23
        alternate_name_exist      = 24
        wrong_icf_name            = 25
        no_authority              = 26
        OTHERS                    = 27 ).
    cl_abap_unit_assert=>assert_subrc( ).
  ENDMETHOD.

  METHOD own_handler.
    DATA lt_handlers TYPE ty_string_tt.
    DATA lo_services TYPE REF TO cl_express_icf_services.
    DATA ls_service  TYPE cl_express_icf_services=>ty_service.

    APPEND 'zcl_svc_a' TO lt_handlers.
    insert_node(
      iv_name     = 'zsvc_a'
      iv_parguid  = default_host( )
      it_handlers = lt_handlers ).

    CREATE OBJECT lo_services.
    ls_service = lo_services->resolve( '/zSvc_A/x/y' ).

    cl_abap_unit_assert=>assert_equals(
      act = ls_service-handlers
      exp = VALUE ty_string_tt( ( `ZCL_SVC_A` ) ) ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_service-active
      exp = abap_true ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_service-script_name
      exp = '/zSvc_A' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_service-path_info
      exp = '/x/y' ).
  ENDMETHOD.

  METHOD inherited_handler.
    DATA lt_handlers TYPE ty_string_tt.
    DATA lv_parent   TYPE icfparguid.
    DATA lo_services TYPE REF TO cl_express_icf_services.
    DATA ls_service  TYPE cl_express_icf_services=>ty_service.

    APPEND 'ZCL_SVC_B' TO lt_handlers.
    lv_parent = insert_node(
      iv_name     = 'zsvc_b'
      iv_parguid  = default_host( )
      it_handlers = lt_handlers ).
    insert_node(
      iv_name    = 'zsvc_bc'
      iv_parguid = lv_parent ).

    CREATE OBJECT lo_services.
    ls_service = lo_services->resolve( '/zsvc_b/zsvc_bc/' ).

    cl_abap_unit_assert=>assert_equals(
      act = ls_service-handlers
      exp = lt_handlers ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_service-script_name
      exp = '/zsvc_b' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_service-path_info
      exp = '/zsvc_bc/' ).
  ENDMETHOD.

  METHOD inactive.
    DATA lt_handlers TYPE ty_string_tt.
    DATA lv_parent   TYPE icfparguid.
    DATA lo_services TYPE REF TO cl_express_icf_services.
    DATA ls_service  TYPE cl_express_icf_services=>ty_service.

    APPEND 'ZCL_SVC_C' TO lt_handlers.
    lv_parent = insert_node(
      iv_name     = 'zsvc_c'
      iv_parguid  = default_host( )
      it_handlers = lt_handlers ).
    insert_node(
      iv_name    = 'zsvc_cc'
      iv_parguid = lv_parent
      iv_active  = abap_false ).

    CREATE OBJECT lo_services.
    ls_service = lo_services->resolve( '/zsvc_c' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_service-active
      exp = abap_true ).

* an inactive node below the node with the handlers
    ls_service = lo_services->resolve( '/zsvc_c/zsvc_cc' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_service-handlers
      exp = lt_handlers ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_service-active
      exp = abap_false ).
  ENDMETHOD.

  METHOD not_found.
    DATA lo_services TYPE REF TO cl_express_icf_services.
    DATA ls_service  TYPE cl_express_icf_services=>ty_service.

    CREATE OBJECT lo_services.
    ls_service = lo_services->resolve( '/zsvc_unknown/x' ).
    cl_abap_unit_assert=>assert_initial( ls_service ).

    ls_service = lo_services->resolve( '/' ).
    cl_abap_unit_assert=>assert_initial( ls_service ).
  ENDMETHOD.

  METHOD no_handler_above.
    DATA lo_services TYPE REF TO cl_express_icf_services.
    DATA ls_service  TYPE cl_express_icf_services=>ty_service.

    insert_node(
      iv_name    = 'zsvc_empty'
      iv_parguid = default_host( ) ).

    CREATE OBJECT lo_services.
    ls_service = lo_services->resolve( '/zsvc_empty/x' ).
    cl_abap_unit_assert=>assert_initial( ls_service ).
  ENDMETHOD.

  METHOD list_services.
    DATA lt_handlers TYPE ty_string_tt.
    DATA lv_parent   TYPE icfparguid.
    DATA lo_services TYPE REF TO cl_express_icf_services.
    DATA lt_list     TYPE cl_express_icf_services=>ty_list.
    DATA ls_listed   LIKE LINE OF lt_list.

    APPEND 'ZCL_SVC_L1' TO lt_handlers.
    APPEND 'ZCL_SVC_L2' TO lt_handlers.
    lv_parent = insert_node(
      iv_name     = 'zSvc_L'
      iv_parguid  = default_host( )
      iv_docu     = 'listed'
      it_handlers = lt_handlers ).
    insert_node(
      iv_name    = 'zsvc_lc'
      iv_parguid = lv_parent ).

    CREATE OBJECT lo_services.
    lt_list = lo_services->list_services( ).

    READ TABLE lt_list INTO ls_listed WITH KEY url = '/zSvc_L/'.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_listed-handlers
      exp = lt_handlers ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_listed-docu
      exp = 'listed' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_listed-active
      exp = abap_true ).

* a node without handlers is not listed
    READ TABLE lt_list WITH KEY url = '/zSvc_L/zsvc_lc/' TRANSPORTING NO FIELDS.
    cl_abap_unit_assert=>assert_subrc( exp = 4 ).
  ENDMETHOD.

ENDCLASS.

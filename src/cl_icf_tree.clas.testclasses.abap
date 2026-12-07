CLASS ltcl_test DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.

  PRIVATE SECTION.
    TYPES ty_string_tt TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    TYPES ty_services TYPE STANDARD TABLE OF icfservice WITH DEFAULT KEY.

    METHODS test1 FOR TESTING RAISING cx_static_check.
    METHODS root FOR TESTING RAISING cx_static_check.
    METHODS insert_and_find FOR TESTING RAISING cx_static_check.
    METHODS nested_url FOR TESTING RAISING cx_static_check.
    METHODS alternative_name FOR TESTING RAISING cx_static_check.
    METHODS get_info_from_serv FOR TESTING RAISING cx_static_check.
    METHODS get_info_unknown FOR TESTING RAISING cx_static_check.
    METHODS handlers FOR TESTING RAISING cx_static_check.
    METHODS insert_twice FOR TESTING RAISING cx_static_check.
    METHODS no_new_virtual_host FOR TESTING RAISING cx_static_check.
    METHODS parent_not_existing FOR TESTING RAISING cx_static_check.
    METHODS change_node FOR TESTING RAISING cx_static_check.
    METHODS delete_node FOR TESTING RAISING cx_static_check.
    METHODS delete_node_with_child FOR TESTING RAISING cx_static_check.

    METHODS default_host
      RETURNING
        VALUE(rv_guid) TYPE icfparguid.

    METHODS insert_service
      IMPORTING
        iv_name        TYPE icfname
        iv_parguid     TYPE icfparguid
        iv_altname     TYPE string OPTIONAL
        iv_docu        TYPE string OPTIONAL
        it_handlers    TYPE ty_string_tt OPTIONAL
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
    cl_abap_unit_assert=>assert_not_initial( rv_guid ).
  ENDMETHOD.

  METHOD insert_service.
    cl_icf_tree=>if_icf_tree~insert_node(
      EXPORTING
        icf_name                  = iv_name
        icfparguid                = iv_parguid
        icfaltnme                 = iv_altname
        icfdocu                   = iv_docu
        doculang                  = 'E'
        icfhandlst                = it_handlers
        package                   = '$TMP'
        icfserdesc                = ''
        icfactive                 = abap_true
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
    cl_abap_unit_assert=>assert_not_initial( rv_guid ).
  ENDMETHOD.

  METHOD test1.

    DATA lv_guid TYPE char25.

    CALL METHOD cl_icf_tree=>if_icf_tree~service_from_url
      EXPORTING
        hostnumber            = 1
      IMPORTING
        icfnodguid            = lv_guid
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6.

    cl_abap_unit_assert=>assert_subrc( ).

    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        hostnumber            = 1
      IMPORTING
        icfnodguid            = lv_guid
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).

    cl_abap_unit_assert=>assert_subrc( ).

  ENDMETHOD.

  METHOD root.
    DATA lv_guid      TYPE icfparguid.
    DATA lv_icf_name  TYPE icfname.
    DATA lv_urlsuffix TYPE string.
    DATA lv_icfactive TYPE abap_bool.

    lv_guid = default_host( ).

    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        url                   = '/'
        hostnumber            = 0
      IMPORTING
        icfnodguid            = lv_guid
        icf_name              = lv_icf_name
        urlsuffix             = lv_urlsuffix
        icfactive             = lv_icfactive
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).
    cl_abap_unit_assert=>assert_subrc( ).

    cl_abap_unit_assert=>assert_equals(
      act = lv_icf_name
      exp = 'DEFAULT_HOST' ).
    cl_abap_unit_assert=>assert_initial( lv_urlsuffix ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_icfactive
      exp = abap_true ).
  ENDMETHOD.

  METHOD insert_and_find.
    DATA lv_inserted  TYPE icfparguid.
    DATA lv_found     TYPE icfparguid.
    DATA lv_icf_name  TYPE icfname.
    DATA lv_urlsuffix TYPE string.
    DATA lv_icfactive TYPE abap_bool.

    lv_inserted = insert_service(
      iv_name    = 'zfind'
      iv_parguid = default_host( ) ).

    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        url                   = '/zFind/more/stuff?query=1'
        hostnumber            = 0
      IMPORTING
        icfnodguid            = lv_found
        icf_name              = lv_icf_name
        urlsuffix             = lv_urlsuffix
        icfactive             = lv_icfactive
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).
    cl_abap_unit_assert=>assert_subrc( ).

    cl_abap_unit_assert=>assert_equals(
      act = lv_found
      exp = lv_inserted ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_icf_name
      exp = 'ZFIND' ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_urlsuffix
      exp = '/more/stuff' ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_icfactive
      exp = abap_true ).
  ENDMETHOD.

  METHOD nested_url.
    DATA lv_parent TYPE icfparguid.
    DATA lv_child  TYPE icfparguid.
    DATA lv_found  TYPE icfparguid.

    lv_parent = insert_service(
      iv_name    = 'znest'
      iv_parguid = default_host( ) ).
    lv_child = insert_service(
      iv_name    = 'zchild'
      iv_parguid = lv_parent ).

    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        url                   = '/znest/zchild/'
        hostnumber            = 0
      IMPORTING
        icfnodguid            = lv_found
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).
    cl_abap_unit_assert=>assert_subrc( ).

    cl_abap_unit_assert=>assert_equals(
      act = lv_found
      exp = lv_child ).
  ENDMETHOD.

  METHOD alternative_name.
    DATA lv_inserted TYPE icfparguid.
    DATA lv_found    TYPE icfparguid.

    lv_inserted = insert_service(
      iv_name    = 'zlongname'
      iv_parguid = default_host( )
      iv_altname = 'zalias' ).

    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        url                   = '/zalias'
        hostnumber            = 0
      IMPORTING
        icfnodguid            = lv_found
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).
    cl_abap_unit_assert=>assert_subrc( ).

    cl_abap_unit_assert=>assert_equals(
      act = lv_found
      exp = lv_inserted ).
  ENDMETHOD.

  METHOD get_info_from_serv.
    DATA lv_parent    TYPE icfparguid.
    DATA lv_child     TYPE icfparguid.
    DATA lt_serv_info TYPE ty_services.
    DATA ls_serv_info LIKE LINE OF lt_serv_info.
    DATA ls_icfdocu   TYPE icfdocu.
    DATA lv_icfdocu   TYPE string.
    DATA lv_url       TYPE string.

    lv_parent = insert_service(
      iv_name    = 'zinfo'
      iv_parguid = default_host( ) ).
    lv_child = insert_service(
      iv_name    = 'zSub'
      iv_parguid = lv_parent
      iv_docu    = 'hello world' ).

    cl_icf_tree=>if_icf_tree~get_info_from_serv(
      EXPORTING
        icf_name          = 'ZSUB'
        icfparguid        = lv_parent
        icf_langu         = 'E'
      IMPORTING
        serv_info         = lt_serv_info
        icfdocu           = ls_icfdocu
        url               = lv_url
      EXCEPTIONS
        wrong_name        = 1
        wrong_parguid     = 2
        incorrect_service = 3
        no_authority      = 4
        OTHERS            = 5 ).
    cl_abap_unit_assert=>assert_subrc( ).

    cl_abap_unit_assert=>assert_equals(
      act = lines( lt_serv_info )
      exp = 1 ).
    READ TABLE lt_serv_info INDEX 1 INTO ls_serv_info.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_serv_info-icfnodguid
      exp = lv_child ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_icfdocu-icf_docu
      exp = 'hello world' ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_url
      exp = '/zinfo/zSub/' ).

* the description can also be read into a text
    cl_icf_tree=>if_icf_tree~get_info_from_serv(
      EXPORTING
        icf_name          = 'ZSUB'
        icfparguid        = lv_parent
        icf_langu         = 'E'
      IMPORTING
        serv_info         = lt_serv_info
        icfdocu           = lv_icfdocu
      EXCEPTIONS
        wrong_name        = 1
        wrong_parguid     = 2
        incorrect_service = 3
        no_authority      = 4
        OTHERS            = 5 ).
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_icfdocu
      exp = 'hello world' ).
  ENDMETHOD.

  METHOD get_info_unknown.
    DATA lt_serv_info TYPE ty_services.

    cl_icf_tree=>if_icf_tree~get_info_from_serv(
      EXPORTING
        icf_name          = 'ZUNKNOWN'
        icfparguid        = default_host( )
        icf_langu         = 'E'
      IMPORTING
        serv_info         = lt_serv_info
      EXCEPTIONS
        wrong_name        = 1
        wrong_parguid     = 2
        incorrect_service = 3
        no_authority      = 4
        OTHERS            = 5 ).
    cl_abap_unit_assert=>assert_subrc( exp = 1 ).
  ENDMETHOD.

  METHOD handlers.
    DATA lv_guid     TYPE icfparguid.
    DATA lt_handlers TYPE ty_string_tt.
    DATA lt_rows     TYPE STANDARD TABLE OF icfhandler WITH DEFAULT KEY.
    DATA ls_row      LIKE LINE OF lt_rows.

    APPEND 'zcl_first' TO lt_handlers.
    APPEND 'ZCL_SECOND' TO lt_handlers.
    lv_guid = default_host( ).
    insert_service(
      iv_name     = 'zhandlers'
      iv_parguid  = lv_guid
      it_handlers = lt_handlers ).

    SELECT * FROM icfhandler INTO TABLE @lt_rows
      WHERE icf_name = 'ZHANDLERS'
      AND icfparguid = @lv_guid
      ORDER BY PRIMARY KEY ##SUBRC_OK.
    cl_abap_unit_assert=>assert_equals(
      act = lines( lt_rows )
      exp = 2 ).
    READ TABLE lt_rows INDEX 1 INTO ls_row.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_row-icforder
      exp = '01' ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_row-icfhandler
      exp = 'ZCL_FIRST' ).
    READ TABLE lt_rows INDEX 2 INTO ls_row.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals(
      act = ls_row-icfhandler
      exp = 'ZCL_SECOND' ).
  ENDMETHOD.

  METHOD insert_twice.
    DATA lt_handlers TYPE ty_string_tt.
    DATA lv_guid     TYPE icfparguid.

    insert_service(
      iv_name    = 'ztwice'
      iv_parguid = default_host( ) ).

    cl_icf_tree=>if_icf_tree~insert_node(
      EXPORTING
        icf_name              = 'ZTWICE'
        icfparguid            = default_host( )
        icfdocu               = ''
        doculang              = 'E'
        icfhandlst            = lt_handlers
        package               = '$TMP'
        icfserdesc            = ''
      IMPORTING
        icfnodguid            = lv_guid
      EXCEPTIONS
        node_already_existing = 1
        OTHERS                = 2 ).
    cl_abap_unit_assert=>assert_subrc( exp = 1 ).
    cl_abap_unit_assert=>assert_initial( lv_guid ).
  ENDMETHOD.

  METHOD no_new_virtual_host.
    DATA lt_handlers TYPE ty_string_tt.

    cl_icf_tree=>if_icf_tree~insert_node(
      EXPORTING
        icf_name            = 'ZHOST'
        icfparguid          = '0000000000000000000000000'
        icfdocu             = ''
        doculang            = 'E'
        icfhandlst          = lt_handlers
        package             = '$TMP'
        icfserdesc          = ''
      EXCEPTIONS
        no_new_virtual_host = 1
        OTHERS              = 2 ).
    cl_abap_unit_assert=>assert_subrc( exp = 1 ).
  ENDMETHOD.

  METHOD parent_not_existing.
    DATA lt_handlers TYPE ty_string_tt.

    cl_icf_tree=>if_icf_tree~insert_node(
      EXPORTING
        icf_name            = 'ZORPHAN'
        icfparguid          = 'NOTHEREAAAAAAAAAAAAAAAAAA'
        icfdocu             = ''
        doculang            = 'E'
        icfhandlst          = lt_handlers
        package             = '$TMP'
        icfserdesc          = ''
      EXCEPTIONS
        parent_not_existing = 1
        OTHERS              = 2 ).
    cl_abap_unit_assert=>assert_subrc( exp = 1 ).
  ENDMETHOD.

  METHOD change_node.
    DATA lv_guid      TYPE icfparguid.
    DATA lt_handlers  TYPE ty_string_tt.
    DATA lt_rows      TYPE STANDARD TABLE OF icfhandler WITH DEFAULT KEY.
    DATA lv_icfactive TYPE abap_bool.
    DATA lv_icfdocu   TYPE string.
    DATA lt_serv_info TYPE ty_services.

    APPEND 'ZCL_BEFORE' TO lt_handlers.
    lv_guid = default_host( ).
    insert_service(
      iv_name     = 'zchange'
      iv_parguid  = lv_guid
      iv_docu     = 'before'
      it_handlers = lt_handlers ).

    CLEAR lt_handlers.
    APPEND 'ZCL_AFTER1' TO lt_handlers.
    APPEND 'ZCL_AFTER2' TO lt_handlers.
    cl_icf_tree=>if_icf_tree~change_node(
      EXPORTING
        icf_name                  = 'ZCHANGE'
        icfparguid                = lv_guid
        icfdocu                   = 'after'
        doculang                  = 'E'
        icfhandlst                = lt_handlers
        package                   = '$TMP'
        icfserdesc                = ''
        icfactive                 = abap_false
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

    SELECT * FROM icfhandler INTO TABLE @lt_rows
      WHERE icf_name = 'ZCHANGE'
      AND icfparguid = @lv_guid
      ORDER BY PRIMARY KEY ##SUBRC_OK.
    cl_abap_unit_assert=>assert_equals(
      act = lines( lt_rows )
      exp = 2 ).

    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        url                   = '/zchange'
        hostnumber            = 0
      IMPORTING
        icfactive             = lv_icfactive
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_icfactive
      exp = abap_false ).

    cl_icf_tree=>if_icf_tree~get_info_from_serv(
      EXPORTING
        icf_name          = 'ZCHANGE'
        icfparguid        = lv_guid
        icf_langu         = 'E'
      IMPORTING
        serv_info         = lt_serv_info
        icfdocu           = lv_icfdocu
      EXCEPTIONS
        wrong_name        = 1
        wrong_parguid     = 2
        incorrect_service = 3
        no_authority      = 4
        OTHERS            = 5 ).
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_icfdocu
      exp = 'after' ).
  ENDMETHOD.

  METHOD delete_node.
    DATA lv_guid     TYPE icfparguid.
    DATA lv_found    TYPE icfparguid.
    DATA lv_icf_name TYPE icfname.
    DATA lt_handlers TYPE ty_string_tt.
    DATA lt_rows     TYPE STANDARD TABLE OF icfhandler WITH DEFAULT KEY.

    APPEND 'ZCL_GONE' TO lt_handlers.
    lv_guid = default_host( ).
    insert_service(
      iv_name     = 'zdelete'
      iv_parguid  = lv_guid
      it_handlers = lt_handlers ).

    lv_icf_name = 'ZDELETE'.
    cl_icf_tree=>if_icf_tree~delete_node(
      EXPORTING
        icfparguid                  = lv_guid
      CHANGING
        icf_name                    = lv_icf_name
      EXCEPTIONS
        no_virtual_host_delete      = 1
        special_service_error       = 2
        enqueue_error               = 3
        node_not_existing           = 4
        node_has_childs             = 5
        node_is_aliased             = 6
        node_not_in_original_system = 7
        transport_error             = 8
        tadir_error                 = 9
        db_error                    = 10
        no_authority                = 11
        OTHERS                      = 12 ).
    cl_abap_unit_assert=>assert_subrc( ).

    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        url                   = '/zdelete'
        hostnumber            = 0
      IMPORTING
        icfnodguid            = lv_found
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals(
      act = lv_found
      exp = lv_guid ).

    SELECT * FROM icfhandler INTO TABLE @lt_rows
      WHERE icf_name = 'ZDELETE'
      AND icfparguid = @lv_guid
      ORDER BY PRIMARY KEY ##SUBRC_OK.
    cl_abap_unit_assert=>assert_initial( lt_rows ).

    cl_icf_tree=>if_icf_tree~delete_node(
      EXPORTING
        icfparguid        = lv_guid
      CHANGING
        icf_name          = lv_icf_name
      EXCEPTIONS
        node_not_existing = 1
        OTHERS            = 2 ).
    cl_abap_unit_assert=>assert_subrc( exp = 1 ).
  ENDMETHOD.

  METHOD delete_node_with_child.
    DATA lv_parent   TYPE icfparguid.
    DATA lv_icf_name TYPE icfname.

    lv_parent = insert_service(
      iv_name    = 'zdelparent'
      iv_parguid = default_host( ) ).
    insert_service(
      iv_name    = 'zdelchild'
      iv_parguid = lv_parent ).

    lv_icf_name = 'ZDELPARENT'.
    cl_icf_tree=>if_icf_tree~delete_node(
      EXPORTING
        icfparguid      = default_host( )
      CHANGING
        icf_name        = lv_icf_name
      EXCEPTIONS
        node_has_childs = 1
        OTHERS          = 2 ).
    cl_abap_unit_assert=>assert_subrc( exp = 1 ).
  ENDMETHOD.

ENDCLASS.

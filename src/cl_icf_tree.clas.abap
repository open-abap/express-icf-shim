CLASS cl_icf_tree DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_icf_tree.
  PRIVATE SECTION.
    TYPES ty_services TYPE STANDARD TABLE OF icfservice WITH DEFAULT KEY.

* every service is below the virtual host DEFAULT_HOST, a node with a parent GUID of zeros,
* it is created at first use
    CONSTANTS c_default_host TYPE icfname VALUE 'DEFAULT_HOST'.
    CONSTANTS c_no_parent TYPE icfparguid VALUE '0000000000000000000000000'.

    CLASS-METHODS default_host
      RETURNING
        VALUE(rv_icfnodguid) TYPE icfnodguid.

    CLASS-METHODS new_guid
      RETURNING
        VALUE(rv_guid) TYPE icfnodguid.

    CLASS-METHODS read_tree
      RETURNING
        VALUE(rt_services) TYPE ty_services.

    CLASS-METHODS write_node_data
      IMPORTING
        iv_icf_name   TYPE icfname
        iv_icfparguid TYPE icfparguid
        iv_icfdocu    TYPE any
        iv_doculang   TYPE sy-langu
        it_icfhandlst TYPE ANY TABLE
        iv_icfactive  TYPE abap_bool.
ENDCLASS.

CLASS cl_icf_tree IMPLEMENTATION.

  METHOD if_icf_tree~service_from_url.
* finds the deepest node matching the path of the url, the rest of the path is returned in urlsuffix
    DATA lt_services TYPE ty_services.
    DATA lt_segments TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    DATA lv_path     TYPE string.
    DATA lv_query    TYPE string.
    DATA lv_segment  TYPE string.
    DATA lv_name     TYPE icfname.
    DATA lv_matched  TYPE i.
    DATA ls_service  TYPE icfservice.
    DATA ls_child    TYPE icfservice.

    CLEAR: urlsuffix, icfnodguid, icf_name, icfactive, icfaltnme.

    SPLIT url AT '?' INTO lv_path lv_query.
    SPLIT lv_path AT '/' INTO TABLE lt_segments.
    DELETE lt_segments WHERE table_line IS INITIAL.

    ls_service-icf_name   = c_default_host.
    ls_service-icfparguid = c_no_parent.
    ls_service-icfnodguid = default_host( ).
    lt_services = read_tree( ).

    LOOP AT lt_segments INTO lv_segment.
      IF strlen( lv_segment ) > 15.
        EXIT.
      ENDIF.
      lv_name = to_upper( lv_segment ).
      READ TABLE lt_services INTO ls_child WITH KEY icfparguid = ls_service-icfnodguid icf_name = lv_name.
      IF sy-subrc <> 0.
        READ TABLE lt_services INTO ls_child WITH KEY icfparguid = ls_service-icfnodguid icfaltnme = lv_name.
        IF sy-subrc <> 0.
          EXIT.
        ENDIF.
      ENDIF.
      ls_service = ls_child.
      lv_matched = lv_matched + 1.
    ENDLOOP.

    lv_matched = lv_matched + 1.
    LOOP AT lt_segments INTO lv_segment FROM lv_matched.
      urlsuffix = urlsuffix && '/' && lv_segment.
    ENDLOOP.

    icfnodguid = ls_service-icfnodguid.
    icf_name   = ls_service-icf_name.
    icfaltnme  = ls_service-icfaltnme.

    SELECT SINGLE icfactive FROM icfservloc INTO @icfactive
      WHERE icf_name = @ls_service-icf_name
      AND icfparguid = @ls_service-icfparguid.
    IF sy-subrc <> 0.
      icfactive = abap_false.
    ENDIF.
  ENDMETHOD.

  METHOD if_icf_tree~get_info_from_serv.
    DATA lt_services TYPE ty_services.
    DATA ls_service  TYPE icfservice.
    DATA ls_docu     TYPE icfdocu.
    DATA lv_name     TYPE icfname.
    DATA lv_parguid  TYPE icfparguid.
    DATA lv_langu    TYPE sy-langu.
    DATA lv_segment  TYPE string.
    DATA lr_line     TYPE REF TO data.
    FIELD-SYMBOLS <ls_line> TYPE any.

    CLEAR: serv_info, icfdocu, url.

    lv_name = to_upper( icf_name ).
    lv_parguid = icfparguid.
    lv_langu = icf_langu.
    lt_services = read_tree( ).

    READ TABLE lt_services INTO ls_service WITH KEY icf_name = lv_name icfparguid = lv_parguid.
    IF sy-subrc <> 0.
      RAISE wrong_name.
    ENDIF.

    CREATE DATA lr_line LIKE LINE OF serv_info.
    ASSIGN lr_line->* TO <ls_line>.
    MOVE-CORRESPONDING ls_service TO <ls_line>.
    INSERT <ls_line> INTO TABLE serv_info.

    SELECT SINGLE * FROM icfdocu INTO @ls_docu
      WHERE icf_name = @lv_name
      AND icfparguid = @lv_parguid
      AND icf_langu = @lv_langu.
    IF sy-subrc = 0.
      IF cl_abap_typedescr=>describe_by_data( icfdocu )->kind = cl_abap_typedescr=>kind_struct.
        MOVE-CORRESPONDING ls_docu TO icfdocu.
      ELSE.
        icfdocu = ls_docu-icf_docu.
      ENDIF.
    ENDIF.

* the path from the virtual host down to the node, in the case of the original names
    WHILE ls_service-icfparguid <> c_no_parent.
      IF ls_service-orig_name IS INITIAL.
        lv_segment = to_lower( ls_service-icf_name ).
      ELSE.
        lv_segment = ls_service-orig_name.
      ENDIF.
      url = '/' && lv_segment && url.
      READ TABLE lt_services INTO ls_service WITH KEY icfnodguid = ls_service-icfparguid.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
    ENDWHILE.
    url = url && '/'.
  ENDMETHOD.

  METHOD if_icf_tree~insert_node.
    DATA ls_service TYPE icfservice.
    DATA lv_parguid TYPE icfparguid.

    CLEAR icfnodguid.

    IF icf_name IS INITIAL.
      RAISE empty_icf_name.
    ELSEIF icfparguid = c_no_parent.
      RAISE no_new_virtual_host.
    ENDIF.

    default_host( ).

    lv_parguid = icfparguid.
    SELECT SINGLE * FROM icfservice INTO @ls_service WHERE icfnodguid = @lv_parguid.
    IF sy-subrc <> 0.
      RAISE parent_not_existing.
    ENDIF.

    CLEAR ls_service.
    ls_service-icf_name   = to_upper( icf_name ).
    ls_service-icfparguid = lv_parguid.
    SELECT SINGLE * FROM icfservice INTO @ls_service
      WHERE icf_name = @ls_service-icf_name
      AND icfparguid = @ls_service-icfparguid.
    IF sy-subrc = 0.
      RAISE node_already_existing.
    ENDIF.

    ls_service-orig_name  = icf_name.
    ls_service-icfaltnme  = to_upper( icfaltnme ).
    ls_service-icfnodguid = new_guid( ).
    INSERT icfservice FROM @ls_service.
    ASSERT sy-subrc = 0.

    write_node_data(
      iv_icf_name   = ls_service-icf_name
      iv_icfparguid = ls_service-icfparguid
      iv_icfdocu    = icfdocu
      iv_doculang   = doculang
      it_icfhandlst = icfhandlst
      iv_icfactive  = icfactive ).

    icfnodguid = ls_service-icfnodguid.
  ENDMETHOD.

  METHOD if_icf_tree~change_node.
    DATA ls_service TYPE icfservice.
    DATA lv_name    TYPE icfname.
    DATA lv_parguid TYPE icfparguid.

    IF icf_name IS INITIAL.
      RAISE empty_icf_name.
    ENDIF.

    lv_name = to_upper( icf_name ).
    lv_parguid = icfparguid.
    SELECT SINGLE * FROM icfservice INTO @ls_service
      WHERE icf_name = @lv_name
      AND icfparguid = @lv_parguid.
    IF sy-subrc <> 0.
      RAISE wrong_icf_name.
    ENDIF.

    ls_service-icfaltnme = to_upper( icfaltnme ).
    UPDATE icfservice FROM @ls_service.
    ASSERT sy-subrc = 0.

    write_node_data(
      iv_icf_name   = ls_service-icf_name
      iv_icfparguid = ls_service-icfparguid
      iv_icfdocu    = icfdocu
      iv_doculang   = doculang
      it_icfhandlst = icfhandlst
      iv_icfactive  = icfactive ).
  ENDMETHOD.

  METHOD if_icf_tree~delete_node.
    DATA ls_service TYPE icfservice.
    DATA ls_child   TYPE icfservice.
    DATA lv_name    TYPE icfname.
    DATA lv_parguid TYPE icfparguid.

    IF icfparguid = c_no_parent.
      RAISE no_virtual_host_delete.
    ENDIF.

    lv_name = to_upper( icf_name ).
    lv_parguid = icfparguid.
    SELECT SINGLE * FROM icfservice INTO @ls_service
      WHERE icf_name = @lv_name
      AND icfparguid = @lv_parguid.
    IF sy-subrc <> 0.
      RAISE node_not_existing.
    ENDIF.

    SELECT SINGLE * FROM icfservice INTO @ls_child WHERE icfparguid = @ls_service-icfnodguid.
    IF sy-subrc = 0.
      RAISE node_has_childs.
    ENDIF.

    DELETE FROM icfservice WHERE icf_name = @lv_name AND icfparguid = @lv_parguid.
    ASSERT sy-subrc = 0.
    DELETE FROM icfservloc WHERE icf_name = @lv_name AND icfparguid = @lv_parguid ##SUBRC_OK.
    DELETE FROM icfdocu WHERE icf_name = @lv_name AND icfparguid = @lv_parguid ##SUBRC_OK.
    DELETE FROM icfhandler WHERE icf_name = @lv_name AND icfparguid = @lv_parguid ##SUBRC_OK.
  ENDMETHOD.

  METHOD default_host.
    DATA ls_service TYPE icfservice.
    DATA ls_loc     TYPE icfservloc.

    SELECT SINGLE icfnodguid FROM icfservice INTO @rv_icfnodguid
      WHERE icf_name = @c_default_host
      AND icfparguid = @c_no_parent.
    IF sy-subrc = 0.
      RETURN.
    ENDIF.

    ls_service-icf_name   = c_default_host.
    ls_service-icfparguid = c_no_parent.
    ls_service-icfnodguid = new_guid( ).
    INSERT icfservice FROM @ls_service.
    ASSERT sy-subrc = 0.

    ls_loc-icf_name   = c_default_host.
    ls_loc-icfparguid = c_no_parent.
    ls_loc-icfactive  = abap_true.
    INSERT icfservloc FROM @ls_loc.
    ASSERT sy-subrc = 0.

    rv_icfnodguid = ls_service-icfnodguid.
  ENDMETHOD.

  METHOD new_guid.
    DATA lv_c32 TYPE sysuuid_c32.
    TRY.
        lv_c32 = cl_system_uuid=>create_uuid_c32_static( ).
      CATCH cx_uuid_error.
        ASSERT 1 = 2.
    ENDTRY.
* the first 25 of the 32 hex digits
    rv_guid = lv_c32.
  ENDMETHOD.

  METHOD read_tree.
    SELECT * FROM icfservice INTO TABLE @rt_services ORDER BY PRIMARY KEY ##SUBRC_OK.
  ENDMETHOD.

  METHOD write_node_data.
* activation, the description in the language given, and the handlers replace what the node had
    DATA ls_loc      TYPE icfservloc.
    DATA ls_docu     TYPE icfdocu.
    DATA ls_handler  TYPE icfhandler.
    DATA lt_handlers TYPE STANDARD TABLE OF icfhandler WITH DEFAULT KEY.
    FIELD-SYMBOLS <lv_handler> TYPE any.

    ls_loc-icf_name   = iv_icf_name.
    ls_loc-icfparguid = iv_icfparguid.
    ls_loc-icfactive  = iv_icfactive.
    MODIFY icfservloc FROM @ls_loc.
    ASSERT sy-subrc = 0.

    DELETE FROM icfdocu
      WHERE icf_name = @iv_icf_name
      AND icfparguid = @iv_icfparguid
      AND icf_langu = @iv_doculang ##SUBRC_OK.
    IF iv_icfdocu IS NOT INITIAL.
      ls_docu-icf_name   = iv_icf_name.
      ls_docu-icfparguid = iv_icfparguid.
      ls_docu-icf_langu  = iv_doculang.
      ls_docu-icf_docu   = iv_icfdocu.
      INSERT icfdocu FROM @ls_docu.
      ASSERT sy-subrc = 0.
    ENDIF.

    DELETE FROM icfhandler WHERE icf_name = @iv_icf_name AND icfparguid = @iv_icfparguid ##SUBRC_OK.
    LOOP AT it_icfhandlst ASSIGNING <lv_handler>.
      ls_handler-icf_name   = iv_icf_name.
      ls_handler-icfparguid = iv_icfparguid.
      ls_handler-icforder   = ls_handler-icforder + 1.
      ls_handler-icfhandler = to_upper( <lv_handler> ).
      APPEND ls_handler TO lt_handlers.
    ENDLOOP.
    IF lt_handlers IS NOT INITIAL.
      INSERT icfhandler FROM TABLE @lt_handlers.
      ASSERT sy-subrc = 0.
    ENDIF.
  ENDMETHOD.

ENDCLASS.

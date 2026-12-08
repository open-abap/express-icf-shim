CLASS cl_express_icf_services DEFINITION PUBLIC FINAL CREATE PUBLIC.
* a snapshot of the ICF service tree, read when the instance is created: finds the
* handlers of a request, and lists the services that have handlers
  PUBLIC SECTION.
    TYPES ty_handlers TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    TYPES: BEGIN OF ty_service,
             handlers    TYPE ty_handlers,
             active      TYPE abap_bool,
             script_name TYPE string,
             path_info   TYPE string,
           END OF ty_service.
    TYPES: BEGIN OF ty_listed,
             url      TYPE string,
             handlers TYPE ty_handlers,
             docu     TYPE string,
             active   TYPE abap_bool,
           END OF ty_listed.
    TYPES ty_list TYPE STANDARD TABLE OF ty_listed WITH DEFAULT KEY.

    METHODS constructor.

    METHODS resolve
      IMPORTING
        iv_path           TYPE string
      RETURNING
        VALUE(rs_service) TYPE ty_service.

    METHODS list_services
      RETURNING
        VALUE(rt_list) TYPE ty_list.

  PRIVATE SECTION.
    CONSTANTS c_no_parent TYPE icfparguid VALUE '0000000000000000000000000'.

    DATA mt_services TYPE STANDARD TABLE OF icfservice WITH DEFAULT KEY.
    DATA mt_locs     TYPE STANDARD TABLE OF icfservloc WITH DEFAULT KEY.
    DATA mt_handlers TYPE STANDARD TABLE OF icfhandler WITH DEFAULT KEY.
    DATA mt_docus    TYPE STANDARD TABLE OF icfdocu WITH DEFAULT KEY.

    METHODS handlers_of
      IMPORTING
        is_node            TYPE icfservice
      RETURNING
        VALUE(rt_handlers) TYPE ty_handlers.

    METHODS is_active
      IMPORTING
        is_node          TYPE icfservice
      RETURNING
        VALUE(rv_active) TYPE abap_bool.

    METHODS url_of
      IMPORTING
        is_node       TYPE icfservice
      RETURNING
        VALUE(rv_url) TYPE string.

    METHODS docu_of
      IMPORTING
        is_node        TYPE icfservice
      RETURNING
        VALUE(rv_docu) TYPE string.
ENDCLASS.

CLASS cl_express_icf_services IMPLEMENTATION.

  METHOD constructor.
    SELECT * FROM icfservice INTO TABLE @mt_services ORDER BY PRIMARY KEY ##SUBRC_OK.
    SELECT * FROM icfservloc INTO TABLE @mt_locs ORDER BY PRIMARY KEY ##SUBRC_OK.
    SELECT * FROM icfhandler INTO TABLE @mt_handlers ORDER BY PRIMARY KEY ##SUBRC_OK.
    SELECT * FROM icfdocu INTO TABLE @mt_docus ORDER BY PRIMARY KEY ##SUBRC_OK.
  ENDMETHOD.

  METHOD resolve.
* as in SAP, a node without handlers uses the handlers of the nearest node above it that
* has handlers. The service is active when every node from the one the url leads to, up to
* the node with the handlers, is active. The script name is the path to the node with the
* handlers, in the case of the request. Nothing is returned when no node has handlers.
* The node is found by CL_ICF_TREE, so the url is matched by the same rules everywhere
    DATA lv_guid     TYPE icfparguid.
    DATA lv_suffix   TYPE string.
    DATA lv_subrc    TYPE i.
    DATA lv_up       TYPE i.
    DATA lv_depth    TYPE i.
    DATA lv_segment  TYPE string.
    DATA ls_node     TYPE icfservice.
    DATA lt_segments TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    DATA lt_suffix   TYPE STANDARD TABLE OF string WITH DEFAULT KEY.

    cl_icf_tree=>if_icf_tree~service_from_url(
      EXPORTING
        url                   = iv_path
        hostnumber            = 0
      IMPORTING
        icfnodguid            = lv_guid
        urlsuffix             = lv_suffix
      EXCEPTIONS
        wrong_application     = 1
        no_application        = 2
        not_allow_application = 3
        wrong_url             = 4
        no_authority          = 5
        OTHERS                = 6 ).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    rs_service-active = abap_true.
    READ TABLE mt_services INTO ls_node WITH KEY icfnodguid = lv_guid.
    lv_subrc = sy-subrc.
    DO.
* DEFAULT_HOST has no handlers
      IF lv_subrc <> 0 OR ls_node-icfparguid = c_no_parent.
        CLEAR rs_service.
        RETURN.
      ENDIF.

      IF is_active( ls_node ) = abap_false.
        rs_service-active = abap_false.
      ENDIF.
      rs_service-handlers = handlers_of( ls_node ).
      IF rs_service-handlers IS NOT INITIAL.
        EXIT.
      ENDIF.

      lv_up = lv_up + 1.
      READ TABLE mt_services INTO ls_node WITH KEY icfnodguid = ls_node-icfparguid.
      lv_subrc = sy-subrc.
    ENDDO.

    SPLIT iv_path AT '/' INTO TABLE lt_segments.
    DELETE lt_segments WHERE table_line IS INITIAL.
    SPLIT lv_suffix AT '/' INTO TABLE lt_suffix.
    DELETE lt_suffix WHERE table_line IS INITIAL.
    lv_depth = lines( lt_segments ) - lines( lt_suffix ) - lv_up.
    LOOP AT lt_segments INTO lv_segment FROM 1 TO lv_depth.
      rs_service-script_name = rs_service-script_name && '/' && lv_segment.
    ENDLOOP.

    IF find( val = iv_path
             sub = rs_service-script_name ) = 0.
      rs_service-path_info = substring( val = iv_path
                                        off = strlen( rs_service-script_name ) ).
    ELSE.
      LOOP AT lt_segments INTO lv_segment FROM lv_depth + 1.
        rs_service-path_info = rs_service-path_info && '/' && lv_segment.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.

  METHOD list_services.
* the nodes that have handlers, sorted by url
    DATA ls_node   TYPE icfservice.
    DATA ls_listed LIKE LINE OF rt_list.

    LOOP AT mt_services INTO ls_node.
      CLEAR ls_listed.
      ls_listed-handlers = handlers_of( ls_node ).
      IF ls_listed-handlers IS INITIAL.
        CONTINUE.
      ENDIF.
      ls_listed-url    = url_of( ls_node ).
      ls_listed-active = is_active( ls_node ).
      ls_listed-docu   = docu_of( ls_node ).
      APPEND ls_listed TO rt_list.
    ENDLOOP.
    SORT rt_list BY url.
  ENDMETHOD.

  METHOD handlers_of.
* in ICFORDER, as the rows are sorted by their key
    DATA ls_row     LIKE LINE OF mt_handlers.
    DATA lv_handler TYPE string.

    LOOP AT mt_handlers INTO ls_row WHERE icf_name = is_node-icf_name AND icfparguid = is_node-icfparguid.
      lv_handler = to_upper( ls_row-icfhandler ).
      APPEND lv_handler TO rt_handlers.
    ENDLOOP.
  ENDMETHOD.

  METHOD is_active.
    DATA ls_loc LIKE LINE OF mt_locs.

    READ TABLE mt_locs INTO ls_loc
      WITH KEY icf_name = is_node-icf_name icfparguid = is_node-icfparguid.
    rv_active = boolc( sy-subrc = 0 AND ls_loc-icfactive = abap_true ).
  ENDMETHOD.

  METHOD url_of.
* the path from the virtual host down to the node, in the case of the original names
    DATA ls_node    TYPE icfservice.
    DATA lv_segment TYPE string.

    ls_node = is_node.
    WHILE ls_node-icfparguid <> c_no_parent.
      IF ls_node-orig_name IS INITIAL.
        lv_segment = to_lower( ls_node-icf_name ).
      ELSE.
        lv_segment = ls_node-orig_name.
      ENDIF.
      rv_url = '/' && lv_segment && rv_url.
      READ TABLE mt_services INTO ls_node WITH KEY icfnodguid = ls_node-icfparguid.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
    ENDWHILE.
    rv_url = rv_url && '/'.
  ENDMETHOD.

  METHOD docu_of.
* in the logon language, else in any language
    DATA ls_docu LIKE LINE OF mt_docus.

    READ TABLE mt_docus INTO ls_docu
      WITH KEY icf_name = is_node-icf_name icfparguid = is_node-icfparguid icf_langu = sy-langu.
    IF sy-subrc <> 0.
      READ TABLE mt_docus INTO ls_docu
        WITH KEY icf_name = is_node-icf_name icfparguid = is_node-icfparguid.
    ENDIF.
    IF sy-subrc = 0.
      rv_docu = ls_docu-icf_docu.
    ENDIF.
  ENDMETHOD.

ENDCLASS.

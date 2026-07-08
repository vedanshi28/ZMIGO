CLASS zcl_batch_chars_qry DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

  INTERFACES if_rap_query_provider.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZCL_BATCH_CHARS_QRY IMPLEMENTATION.


   METHOD if_rap_query_provider~select.

     DATA: lv_skip     TYPE i, " Declare lv_skip as an integer
           lv_top      TYPE i,
           lv_max_rows TYPE i.

     lv_top = io_request->get_paging( )->get_page_size( ).
     lv_skip = io_request->get_paging( )->get_offset( ).
     lv_max_rows = COND #( WHEN lv_top = if_rap_query_paging=>page_size_unlimited THEN 0 ELSE lv_top ).


*      DATA(lt_clause)  = io_request->get_filter( )->get_as_ranges( ).
     DATA(lt_parameters)  = io_request->get_parameters( ).
     DATA(lt_fileds)  = io_request->get_requested_elements( ).
     DATA(lt_sort)  = io_request->get_sort_elements( ).

     TRY.
         DATA(lt_Filter_cond) = io_request->get_filter( )->get_as_ranges( ).
       CATCH cx_rap_query_filter_no_range INTO DATA(lx_no_sel_option).
         CLEAR lt_Filter_cond.  " Ignore error and continue
     ENDTRY.

     LOOP AT lt_filter_cond INTO DATA(ls_filter_cond).
       IF ls_filter_cond-name = to_upper( 'Material' ).
         DATA(lt_plant) = ls_filter_cond-range[].
       ELSEIF ls_filter_cond-name = to_upper( 'Batch' ).
         DATA(lt_customer) = ls_FILTER_cond-range[].
       ELSEIF ls_filter_cond-name = to_upper( 'CharcInternalID' ).
         DATA(lt_date) = ls_filter_cond-range[].
       ENDIF.
     ENDLOOP.

     SELECT FROM I_BatchCharacteristicTP_2 AS a
        left JOIN I_BatchCharacteristicValueTP_2 AS v ON a~Material = v~Material AND a~Batch = v~Batch AND a~CharcInternalID = v~CharcInternalID
        left JOIN I_ClfnCharacteristic AS b ON a~CharcInternalID = b~CharcInternalID
        LEFT OUTER JOIN I_ClfnCharcDescForKeyDate( P_KeyDate = @( cl_abap_context_info=>get_system_date(  ) ) ) AS c ON a~CharcInternalID = c~CharcInternalID
                                        AND c~Language = @sy-langu
        FIELDS a~Material, a~Batch, a~CharcInternalID,  b~Characteristic, c~CharcDescription,
        CASE b~CharcDataType
              WHEN 'NUM'  THEN CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
              WHEN 'CHAR' THEN CAST( v~CharcValue AS CHAR( 50 ) )
              WHEN 'DATE' THEN CAST( v~CharcFromDate AS CHAR( 50 ) )
              WHEN 'TIME' THEN CAST( v~CharcFromTime AS CHAR( 50 ) )
              ELSE CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
        END AS CharcValue
        where a~Material IN @lt_plant AND a~Batch IN @lt_customer AND a~CharcInternalID IN @lt_date
        ORDER BY a~Material, a~Batch, a~CharcInternalID
        INTO TABLE @DATA(lt_results)
        OFFSET @lv_skip UP TO @lv_top ROWS.

     io_response->set_data( lt_results ).
     io_response->set_total_number_of_records( lines( lt_results ) ).



   ENDMETHOD.
ENDCLASS.

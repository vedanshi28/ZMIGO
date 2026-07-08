CLASS zcl_test DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_oo_adt_classrun .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZCL_TEST IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.


    DATA(cid) = zcl_uniqidgen=>getcid(  ).
    MODIFY ENTITIES OF I_BatchTP_2
         ENTITY Batch
           CREATE FIELDS ( Material BatchIdentifyingPlant )
          WITH VALUE #( ( %cid = cid
                          Material = '000000200000000000'
                          BatchIdentifyingPlant = ''
                          %control-Material              = cl_abap_behv=>flag_changed
                          %control-BatchIdentifyingPlant              = cl_abap_behv=>flag_changed ) )
          ENTITY Batch
          CREATE BY \_BatchPlantTP
          FIELDS ( Material Plant )
          WITH VALUE #( ( %cid_ref = cid
                          Batch = space
                          Material = '000000200000000000'
                          %target = VALUE #( ( %cid                       = zcl_uniqidgen=>getcid(  )
                                          Plant                           = '01BM'
                                          %control-Plant                  = cl_abap_behv=>flag_changed
                                      ) )
                        ) )
         MAPPED   DATA(ls_create_mappedi2)
            FAILED   DATA(ls_create_failedi2)
            REPORTED DATA(ls_create_reportedi2).

    IF ls_create_failedi2 IS INITIAL.

      COMMIT ENTITIES BEGIN
      RESPONSE OF I_BatchTP_2
      FAILED DATA(commit_failedi2)
      REPORTED DATA(commit_reportedi2).

      IF ls_create_failedi2 IS INITIAL AND commit_failedi2 IS INITIAL AND lines( ls_create_mappedi2-batch ) > 0.
        LOOP AT ls_create_mappedi2-batch ASSIGNING FIELD-SYMBOL(<fs_migo>).
*          CONVERT KEY OF I_BatchTP_2 FROM <fs_migo>-%pid TO <fs_migo>-%key.
          DATA(migo_no) = <fs_migo>-%key-Batch.
        ENDLOOP.

      ELSE.
        ROLLBACK ENTITIES.
      ENDIF.

      COMMIT ENTITIES END.
    ENDIF.


    IF migo_no IS INITIAL.

      " Handle errors
      DATA lv_error TYPE string.

      IF lines( commit_reportedi2-batch ) > 0.
        lv_error = |{ sy-msgid } { sy-msgno }|.
      ENDIF.

      LOOP AT ls_create_reportedi2-batch ASSIGNING FIELD-SYMBOL(<fs_error3>).
        lv_error = | { <fs_error3>-%msg->if_message~get_text( ) } |.
      ENDLOOP.

      LOOP AT ls_create_reportedi2-batchplant ASSIGNING FIELD-SYMBOL(<fs_error4>).
        lv_error = | { <fs_error4>-%msg->if_message~get_text( ) } |.
      ENDLOOP.

      LOOP AT commit_reportedi2-batch ASSIGNING FIELD-SYMBOL(<fs_error>).
        lv_error = | { <fs_error>-%msg->if_message~get_text( ) } |.
      ENDLOOP.

      LOOP AT commit_reportedi2-batchplant ASSIGNING FIELD-SYMBOL(<fs_error1>).
        lv_error = | { <fs_error1>-%msg->if_message~get_text( ) } |.
      ENDLOOP.
*           lv_res_body-IsSuccess = 'false'.

    ENDIF.

   DATA ls_cred TYPE zobd_cred.

   ls_cred = VALUE #(
      cred_id    = 'DEFAULT'
      object     = 'OBD'
      dev_url    = 'https://my438305-api.s4hana.cloud.sap'
      test_url   = 'https://my438616-api.s4hana.cloud.sap'
      prd_url    = 'https://my441207-api.s4hana.cloud.sap'
      api_user   = 'VINAY_KUMAR'
      api_secret = '9di<+oFU[rqT@N#+8gh-Bj$8We~G3R>+$qYa->p{'
    ).

    MODIFY zobd_cred FROM @ls_cred.

    IF sy-subrc = 0.
      COMMIT WORK.
      out->write( 'Credential row saved to zobd_cred.' ).
    ELSE.
      ROLLBACK WORK.
      out->write( 'Insert failed.' ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.

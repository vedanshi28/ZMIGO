@EndUserText.label: 'Batch Characteristics CDS'
@ObjectModel.query.implementedBy: 'ABAP:ZCL_BATCH_CHARS_QRY'
define custom entity ZI_BATCH_CHARACTERS

{
    key Material : matnr;
    key Batch : charg_d;
    key CharcInternalID : abap.numc( 10 );
    Characteristic : abap.char( 40 );
    CharcDescription : abap.char( 40 );
    CharcValue : abap.char( 50 );
     
}

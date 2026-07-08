TYPES:BEGIN OF ty_req_item,
          Material TYPE matnr,
          Plant TYPE werks_d,
          Location TYPE lgort_d,
          Batch TYPE charg_d,
          Quantity TYPE menge_d,
          Movementtype TYPE bwart,
          Unit TYPE meins,
          ManufacturingOrder TYPE aufnr,
          convertedquantity  type menge_d,
          alternativeunit    type meins,
      END OF ty_req_item.

TYPES: tt_req_items TYPE STANDARD TABLE OF ty_req_item WITH DEFAULT KEY.
TYPES: tt_req_batch_chars TYPE STANDARD TABLE OF zi_batch_characters WITH DEFAULT KEY.

TYPES: BEGIN OF ty_req_body,
          DocumentDate TYPE d,
          PostingDate TYPE d,
          HeaderText TYPE string,
          ReferenceDocument TYPE string,
          ProdDividedItem TYPE tt_req_items,
          BatchClassifications TYPE tt_req_batch_chars,
       END OF ty_req_body.

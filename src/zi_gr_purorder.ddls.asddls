@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'CDS FOR GOODS RECIEPT OF PURCHASE ORDER'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_GR_PURORDER
  as select distinct from I_PurchaseOrderAPI01     as a
    inner join            I_PurchaseOrderItemAPI01 as b on a.PurchaseOrder = b.PurchaseOrder
    left outer join       I_ProductUnitsOfMeasure  as c on  b.Material =  c.Product
                                                        and b.BaseUnit != c.AlternativeUnit
{
  key a.PurchaseOrder,
  key b.PurchaseOrderItem,
  key b.Material,
      b._ProductText.ProductName as materialname,
      @Semantics.quantity.unitOfMeasure: 'BaseUnit'
      b.OrderQuantity,
      b.BaseUnit,
      b.StorageLocation,
      b.Plant,
      a.Supplier,
      a._Supplier.SupplierName,
      c.AlternativeUnit,
      c.QuantityNumerator,
      c.QuantityDenominator

}

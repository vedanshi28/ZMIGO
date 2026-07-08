@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'CDS for Batch Value Help'
@Metadata.ignorePropagatedAnnotations: true

define view entity ZCDS_BatchVH 
  as select distinct from I_StockQuantityCurrentValue_2( P_DisplayCurrency : 'INR' ) as a
  inner join I_ProductDescription as b on a.Product = b.Product

{
    key a.Batch,
    key a.Product as Material,
    key a.Plant,
    key a.StorageLocation, 
    b.ProductDescription as ProductName,
    @Semantics.quantity.unitOfMeasure: 'BaseUnit'
    a.MatlWrhsStkQtyInMatlBaseUnit as MatlStkIncrQtyInMatlBaseUnit,
    '' as MatlCnsmpnQtyInMatlBaseUnit,
    a.MaterialBaseUnit as BaseUnit
}where a.MatlWrhsStkQtyInMatlBaseUnit is not initial and a.InventoryStockType = '01'

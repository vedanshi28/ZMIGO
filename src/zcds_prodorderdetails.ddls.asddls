@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'ProdUCTION ORDER ITEM DETAILS'
define view entity ZCDS_PRODORDERDETAILS 
  as select from I_ProductionOrderComponent as a
  left outer join I_ProductUnitsOfMeasure as c on a.Material = c.Product and a.BaseUnit != c.AlternativeUnit
  inner join I_ProductDescription as b on a.Material = b.Product and b.Language = $session.system_language
{
    key a.ProductionOrder,
    key a.Material,
    b.ProductDescription as ProductName,
    a.Plant,
    a.GoodsMovementType,
    c.AlternativeUnit,
    c.QuantityNumerator,
    c.QuantityDenominator,
    a.Batch,
    @Semantics.quantity.unitOfMeasure: 'BaseUnit'
    a.RequiredQuantity,
    a.BaseUnit,
    a.StorageLocation
}

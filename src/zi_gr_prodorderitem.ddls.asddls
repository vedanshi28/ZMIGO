@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Goods Receipt Production Order Item CDS'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_GR_PRODORDERITEM as select from I_ProductionOrderItem as a
 inner join I_ProductDescription as b on a.Product = b.Product and b.Language = $session.system_language
  left outer join I_ProductUnitsOfMeasure as c on a.Product = c.Product and a.BaseUnit != c.AlternativeUnit
{
    key a.ProductionOrder,
    key a.ProductionOrderItem,
        a.Product,
        b.ProductDescription as ProductName,
        a.ProductionPlant as Plant,
        '101' as GoodsMovementType,
        a.StorageLocation,
        a.Batch,
        @Semantics.quantity.unitOfMeasure: 'ProductionUnit'
        a.PlannedTotalQty as PlannedTotalQty,
        @Semantics.quantity.unitOfMeasure: 'ProductionUnit'
        a.GoodsReceiptQty as ConfirmedTotalQty,
        a.ProductionUnit,
        c.AlternativeUnit,
        c.QuantityNumerator,
        c.QuantityDenominator
    
}

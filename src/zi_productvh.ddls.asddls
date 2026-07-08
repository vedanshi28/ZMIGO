@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Valhue Help for Product'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_PRODUCTVH as select from I_ProductVH_2 as a
  left outer join I_ProductUnitsOfMeasure as c on a.Product = c.Product and a.BaseUnit != c.AlternativeUnit
{

    key a.Product,
    a._Text.ProductDescription as ProductName,
    c.AlternativeUnit,
    c.QuantityNumerator,
    c.QuantityDenominator,
    a.ProductDescription,
    a.ProductType,
    a.BaseUnit
}

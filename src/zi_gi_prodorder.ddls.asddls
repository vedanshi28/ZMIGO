@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'ProdI_ManufacturingOrderuction Order Header'
define view entity ZI_GI_ProdOrder
  as select distinct from I_MfgOrderWithStatus as a
   inner join I_ProductionOrderOperation_2 as c on a.ManufacturingOrder = c.ProductionOrder
   inner join I_WorkCenter as d on c.WorkCenterInternalID = d.WorkCenterInternalID
    left outer join       I_ProductText        as b on a.Material = b.Product
{
  key a.ManufacturingOrder,
      a.Material,
      d.WorkCenter,
      cast(a.CreationDate as abap.dats) as PoDate,
      b.ProductName,
      a.ManufacturingOrderCategory,
      a.ManufacturingOrderType          as OrderType,
      a.OrderIsReleased,
      a.ProductionPlant as Plant

}
where
      a.OrderIsReleased             = 'X'
  and a.OrderIsLocked               = ''
  and a.OrderIsTechnicallyCompleted = ''
  and a.OrderIsClosed               = ''
  and a.OrderIsDeleted              = ''

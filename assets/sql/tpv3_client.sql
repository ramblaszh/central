-- =============================================
-- TPV Client Database Schema for Central
-- GENERATED from madisatpv/lib/server/tpv3.sql.
-- Run: dart run tool/regenerate_tpv3_client_schema.dart
-- =============================================

-- ActionLog
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ActionLog')
CREATE TABLE [dbo].[ActionLog](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Type] [int] NULL,
	[ReasonText] [nvarchar](200) NULL,
	[Description] [nvarchar](500) NULL,
	[Table1] [int] NULL,
	[Table2] [int] NULL,
	[OperatorId] [int] NULL,
	[OperatorName] [nvarchar](50) NULL,
	[TotalAmount] [float] NULL,
	[Article] [nvarchar](200) NULL,
	[Quantity] [float] NULL,
	[DiscountPercent] [float] NULL,
	[DiscountAmount] [float] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[AccountDate] [date] NULL,
	[Turn] [int] NULL,
	[TERMId] [nvarchar](50) NULL,
	[STOREId] [nvarchar](100) NULL,
 CONSTRAINT [PK_ActionLog] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ActionLogType
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ActionLogType')
CREATE TABLE [dbo].[ActionLogType](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Type] [nvarchar](100) NULL,
 CONSTRAINT [PK_ActionLogType] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- CashOperationType
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CashOperationType')
CREATE TABLE [dbo].[CashOperationType](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Type] [nvarchar](100) NOT NULL,
 CONSTRAINT [PK_CashOperationType] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- CashOperation
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CashOperation')
CREATE TABLE [dbo].[CashOperation](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Type] [int] NULL,
	[Description] [nvarchar](255) NULL,
	[Notes] [nvarchar](max) NULL,
	[OperatorID] [int] NULL,
	[OperatorName] [nvarchar](100) NULL,
	[Amount] [float] NULL,
	[AccountDate] [date] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[DeclarationJSON] [nvarchar](max) NULL,
	[TERMId] [nvarchar](100) NULL,
	[Turn] [int] NULL,
	[STOREId] [nvarchar](100) NULL,
 CONSTRAINT [PK_CashOperation] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- CashDrawerState
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CashDrawerState')
CREATE TABLE [dbo].[CashDrawerState](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[CreationDate] [datetime] NULL,
	[TERMId] [nvarchar](100) NULL,
	[LastModified] [datetime] NULL,
	[AccountDate] [date] NULL,
	[ClosedDate] [datetime] NULL,
	[InitialAmount] [decimal](18,2) NOT NULL DEFAULT 0.00,
	[Amount] [decimal](18,2) NOT NULL DEFAULT 0.00,
	[FinalAmount] [decimal](18,2) NOT NULL DEFAULT 0.00,
	[DeclaredAmount] [decimal](18,2) NOT NULL DEFAULT 0.00,
	[ChargedAmount] [decimal](18,2) NOT NULL DEFAULT 0.00,
	[RefundedAmount] [decimal](18,2) NOT NULL DEFAULT 0.00,
	[WithdrawnAmount] [decimal](18,2) NOT NULL DEFAULT 0.00,
	[AddedAmount] [decimal](18,2) NOT NULL DEFAULT 0.00,
	[Status] [nvarchar](20) NULL DEFAULT 'open',
	[Turn] [int] NOT NULL DEFAULT 0,
	[STOREId] [nvarchar](100) NULL,
 CONSTRAINT [PK_CashDrawerState] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Allergen
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Allergen')
CREATE TABLE [dbo].[Allergen](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[AllergenNo] [int] NULL,
	[Name] [nvarchar](100) NULL,
	[Image] [nvarchar](500) NULL,
	[Icon] [varbinary](max) NULL,
 CONSTRAINT [PK_Allergen] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- AllergenTranslation
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'AllergenTranslation')
CREATE TABLE [dbo].[AllergenTranslation](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[LanguageId] [int] NULL,
	[Translation] [nvarchar](200) NULL,
	[Allergen] [int] NULL,
 CONSTRAINT [PK_AllergenTranslation] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleCategory
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleCategory')
CREATE TABLE [dbo].[ArticleCategory](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](100) NULL,
	[ParentCategory] [int] NULL,
	[ArticleType] [int] NULL,
	[DefaultTaxType] [int] NULL,
	[DefaultUnit] [int] NULL,
	[StopSales] [bit] NULL,
	[Image] [varbinary](max) NULL,
	[ImageName] [nvarchar](100) NULL,
	[Inactive] [bit] NULL,
	[isWeb] [bit] NULL,
	[CategoryType] [int] NULL DEFAULT 0,
	[Color] [nvarchar](50) NULL,

	[Order] [int] NULL,
 CONSTRAINT [PK_ArticleCategory] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- ArticleCategoryLanguage
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleCategoryLanguage')
CREATE TABLE [dbo].[ArticleCategoryLanguage](
	[ArticleCategoryId] [int] NOT NULL,
	[Language] [nvarchar](10) NOT NULL,
	[Description] [nvarchar](500) NOT NULL,
 CONSTRAINT [PK_ArticleCategoryLanguage] PRIMARY KEY CLUSTERED
(
	[ArticleCategoryId] ASC,
	[Language] ASC
),
 CONSTRAINT [FK_ArticleCategoryLanguage_ArticleCategory]
  FOREIGN KEY([ArticleCategoryId]) REFERENCES [dbo].[ArticleCategory] ([ID])
  ON DELETE CASCADE
) ON [PRIMARY]
GO
-- ArticleCategoryRestaurant
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleCategoryRestaurant')
CREATE TABLE [dbo].[ArticleCategoryRestaurant](
	[ID] [int] NOT NULL,
	[KitchenPrinter] [int] NULL,
	[KitchenPrinterGroup] [int] NULL,
	[KitchenMonitor] [int] NULL,
	[KitchenMonitorGroup] [int] NULL,
	[ArticleGroupModifier] [int] NULL,
    [GridRow] [int] NULL DEFAULT 0,
	[GridColumn] [int] NULL DEFAULT 0,
	[Color] [nvarchar](50) NULL,
	[TextColor] [nvarchar](20) NULL,
	[SuppressKitchenPrint] [bit] NULL DEFAULT 0,
	[SuppressKitchenMonitor] [bit] NULL DEFAULT 0,
 CONSTRAINT [PK_ArticleCategoryRestaurant] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleGroupModifier
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleGroupModifier')
CREATE TABLE [dbo].[ArticleGroupModifier](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[GroupNo] [int] NULL,
	[Description] [nvarchar](255) NULL,
	[LongDescription] [nvarchar](500) NULL,
	[IsMandatory] [bit] NULL,
	[AllowMultipleSelection] [bit] NULL,
	[MinimumSelections] [int] NULL,
	[MaximumSelections] [int] NULL,
	[DisplayOrder] [int] NULL,
	[IsActive] [bit] NULL,
	[IsFreeModifier] [bit] NULL,
	[Color] [nvarchar](20) NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_ArticleGroupModifier] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleLanguage
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleLanguage')
CREATE TABLE [dbo].[ArticleLanguage](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Language] [nvarchar](10) NULL,
	[Translation] [nvarchar](255) NULL,
	[Description] [nvarchar](500) NULL,
	[MenuItem] [int] NULL,
 CONSTRAINT [PK_ArticleLanguage] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleModifier
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleModifier')
CREATE TABLE [dbo].[ArticleModifier](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ModifierNo] [int] NULL,
	[Description] [nvarchar](255) NULL,
	[LongDescription] [nvarchar](500) NULL,
	[IsMandatory] [bit] NULL,
	[AllowMultipleSelection] [bit] NULL,
	[MinimumSelections] [int] NULL,
	[MaximumSelections] [int] NULL,
	[DisplayOrder] [int] NULL,
	[IsActive] [bit] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[Article] [int] NULL,
	[MenuItem] [int] NULL,
 CONSTRAINT [PK_ArticleModifier] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleModifierItem
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleModifierItem')
CREATE TABLE [dbo].[ArticleModifierItem](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ItemNo] [bigint] NULL,
	[Description] [nvarchar](255) NULL,
	[LongDescription] [nvarchar](500) NULL,
	[ExtraPrice] [money] NULL,
	[DisplayOrder] [int] NULL,
	[Color] [nvarchar](20) NULL,
	[IsDefault] [bit] NULL,
	[IsActive] [bit] NULL,
	[IsAvailable] [bit] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[Notes] [nvarchar](500) NULL,
	[ArticleGroupModifier] [int] NULL,
	[LinkedArticle] [int] NULL,
	[ModifierType] [int] NULL DEFAULT 0,
 CONSTRAINT [PK_ArticleModifierItem] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleRestaurant
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleRestaurant')
CREATE TABLE [dbo].[ArticleRestaurant](
	[ID] [int] NOT NULL,
	[ImageProperty] [varbinary](max) NULL,
	[Visible] [bit] NULL,
	[Status] [int] NULL,
	[Favorite] [bit] NULL,
	[OrdenFavorite] [int] NULL,
	[Orden] [int] NULL,
	[KitchenPrinter] [int] NULL,
	[KitchenPrinterGroup] [int] NULL,
	[KitchenMonitor] [int] NULL,
	[KitchenMonitorGroup] [int] NULL,
	[CategoryRestaurant] [int] NULL,
	[GridRow] [int] NULL DEFAULT 0,
	[GridColumn] [int] NULL DEFAULT 0,
	[GridColumns] [int] NULL DEFAULT 0,
	[Color] [nvarchar](50) NULL,
	[TextColor] [nvarchar](20) NULL,
	[FavoriteGridRow] [int] NULL DEFAULT 0,
	[FavoriteGridColumn] [int] NULL DEFAULT 0,
	[FavoriteGridColumns] [int] NULL DEFAULT 0,
	[FavoriteColor] [nvarchar](50) NULL,
	[FavoriteTextColor] [nvarchar](20) NULL,
 CONSTRAINT [PK_ArticleRestaurant] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- ArticleGrocery
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleGrocery')
CREATE TABLE [dbo].[ArticleGrocery](
	[ID] [int] NOT NULL,
	[Visible] [bit] NULL,
	[Status] [int] NULL,
	[Orden] [int] NULL,
	[CategoryGrocery] [int] NULL,
	[GridRow] [int] NULL DEFAULT 0,
	[GridColumn] [int] NULL DEFAULT 0,
	[Color] [nvarchar](50) NULL,
	[TextColor] [nvarchar](20) NULL,
 CONSTRAINT [PK_ArticleGrocery] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleRestaurantArticles_AllergenAllergens
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleRestaurantArticles_AllergenAllergens')
CREATE TABLE [dbo].[ArticleRestaurantArticles_AllergenAllergens](
	[Allergens] [int] NULL,
	[Articles] [int] NULL,
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
 CONSTRAINT [PK_ArticleRestaurantArticles_AllergenAllergens] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers')
CREATE TABLE [dbo].[ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers](
	[ArticleGroupModifiers] [int] NULL,
	[Articles] [int] NULL,
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
 CONSTRAINT [PK_ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleGroupModifier_ArticleModifierItem
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleGroupModifier_ArticleModifierItem')
CREATE TABLE [dbo].[ArticleGroupModifier_ArticleModifierItem](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ArticleGroupModifier] [int] NULL,
	[ArticleModifierItem] [int] NULL,
	[DisplayOrder] [int] NULL DEFAULT 0,
 CONSTRAINT [PK_ArticleGroupModifier_ArticleModifierItem] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Articles
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Articles')
CREATE TABLE [dbo].[Articles](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ArticleId] [nvarchar](100) NULL,
	[EanCode] [nvarchar](100) NULL,
	[Category] [int] NULL,
	[Family] [int] NULL,
	[SubFamily] [int] NULL,
	[Price] [money] NULL,
	[Tax] [int] NULL,
	[TaxCategory] [int] NULL,
	[Description] [nvarchar](100) NULL,
	[Units] [int] NULL,
	[LongDescription] [nvarchar](1024) NULL,
	[Notes] [nvarchar](max) NULL,
	[ItemType] [int] NULL,
	[Weight] [money] NULL,
	[Inactive] [bit] NULL,
	[StopSales] [bit] NULL,
	[IsEditable] [bit] NULL,
	[CostPrice] [money] NULL,
	[Barcode] [nvarchar](100) NULL,
	[IsOpenPrice] [bit] NULL,
	[MediaId] [int] NULL,
 CONSTRAINT [PK_Articles] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- Providers
IF OBJECT_ID('dbo.Providers', 'U') IS NULL
BEGIN
  CREATE TABLE [dbo].[Providers] (
    [ID] INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    [Name] NVARCHAR(255) NOT NULL,
    [TaxId] NVARCHAR(100) NULL,
    [Email] NVARCHAR(255) NULL,
    [Phone] NVARCHAR(100) NULL,
    [Address] NVARCHAR(1000) NULL,
    [Notes] NVARCHAR(MAX) NULL
  );
END;
GO
-- ArticleProviders
IF OBJECT_ID('dbo.ArticleProviders', 'U') IS NULL
BEGIN
  CREATE TABLE [dbo].[ArticleProviders] (
    [ID] INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    [ArticleId] INT NOT NULL,
    [ProviderId] INT NOT NULL,
    CONSTRAINT [UQ_ArticleProviders] UNIQUE ([ArticleId], [ProviderId]),
    CONSTRAINT [FK_ArticleProviders_Article] FOREIGN KEY ([ArticleId])
      REFERENCES [dbo].[Articles]([ID]) ON DELETE CASCADE,
    CONSTRAINT [FK_ArticleProviders_Provider] FOREIGN KEY ([ProviderId])
      REFERENCES [dbo].[Providers]([ID]) ON DELETE CASCADE
  );
  CREATE INDEX [IX_ArticleProviders_ProviderId] ON [dbo].[ArticleProviders]([ProviderId]);
END;
GO
-- ArticlesEan
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticlesEan')
CREATE TABLE [dbo].[ArticlesEan](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ArticleId] [int] NOT NULL,
	[EanCode] [nvarchar](100) NOT NULL,
 CONSTRAINT [PK_ArticlesEan] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ArticleUnits
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleUnits')
CREATE TABLE [dbo].[ArticleUnits](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Unity] [nvarchar](100) NULL,
	[Name] [nvarchar](100) NULL,
	[Decimals] [int] NULL,
	[BasicUnit] [int] NULL,
	[BasicUnitFactor] [money] NULL,
	[Inactive] [bit] NULL,
 CONSTRAINT [PK_ArticleUnits] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ClientAddresses
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ClientAddresses')
CREATE TABLE [dbo].[ClientAddresses](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Entity] [int] NULL,
	[Name] [nvarchar](100) NULL,
	[Address] [nvarchar](100) NULL,
	[Phone] [nvarchar](100) NULL,
	[Notes] [nvarchar](max) NULL,
	[IsDefaultAddress] [bit] NULL,
	[Inactive] [bit] NULL,
	[BranchReference] [nvarchar](100) NULL,

	[Street] [nvarchar](100) NULL,
	[StreetNumber] [nvarchar](100) NULL,
	[Floor] [nvarchar](100) NULL,
	[Apartment] [nvarchar](100) NULL,
	[Neighborhood] [nvarchar](100) NULL,
	[City] [int] NULL,
	[Country] [nvarchar](100) NULL,
	[Latitude] [float] NULL,
	[Longitude] [float] NULL,
 CONSTRAINT [PK_ClientAddresses] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- EntityCategorys
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'EntityCategorys')
CREATE TABLE [dbo].[EntityCategorys](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](100) NULL,
	[Order] [int] NULL,
 CONSTRAINT [PK_EntityCategorys] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- EntityDocumentTypes
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'EntityDocumentTypes')
CREATE TABLE [dbo].[EntityDocumentTypes](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](100) NULL,
	[TaxAgencyCode] [int] NULL,
	[Inactive] [bit] NULL,
 CONSTRAINT [PK_EntityDocumentTypes] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Entitys
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Entitys')
CREATE TABLE [dbo].[Entitys](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Lead] [bit] NULL,
	[EntityRole] [int] NULL,
	[TaxAddress] [nvarchar](100) NULL,
	[Email] [nvarchar](100) NULL,
	[DocumentType] [int] NULL,
	[TaxId] [nvarchar](100) NULL,
	[TaxCategory] [int] NULL,
	[DefaultCurrency] [nvarchar](3) NULL,
	[PaymentTerms] [int] NULL,
	[Discount] [money] NULL,
	[Notes] [nvarchar](max) NULL,
	[Inactive] [bit] NULL,
	[Reference] [nvarchar](100) NULL,
	[ClientCategory] [int] NULL,
	[CreditLimit] [money] NULL,
	[Credit] [float] NOT NULL CONSTRAINT [DF_Entitys_Credit] DEFAULT 0,
	[CreditPaymentEnabled] [bit] NOT NULL CONSTRAINT [DF_Entitys_CreditPaymentEnabled] DEFAULT 0,
	[CreditPaymentMode] [nvarchar](20) NOT NULL CONSTRAINT [DF_Entitys_CreditPaymentMode] DEFAULT N'normal',
	[CreditStatus] [int] NULL,

	[Birthday] [datetime] NULL,
	[Phone] [nvarchar](100) NULL,

	[CreatedByUser] [int] NULL,
 CONSTRAINT [PK_Entitys] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- EntityTypes
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'EntityTypes')
CREATE TABLE [dbo].[EntityTypes](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](100) NULL,
	[Order] [int] NULL,
 CONSTRAINT [PK_EntityTypes] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Cities
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Cities')
CREATE TABLE [dbo].[Cities](
	[ID] [int] NOT NULL,
	[ZipCode] [nvarchar](20) NULL,
	[Name] [nvarchar](100) NULL,
	[State] [int] NULL,
 CONSTRAINT [PK_Cities] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Company
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Company')
CREATE TABLE [dbo].[Company](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Phone] [nvarchar](100) NULL,
	[Phone2] [nvarchar](100) NULL,
	[Address] [nvarchar](100) NULL,
	[Web] [nvarchar](100) NULL,
	[SocialNetworks] [nvarchar](100) NULL,
	[TaxId] [nvarchar](100) NULL,
	[TaxCategory] [int] NULL,
	[Logo] [varbinary](max) NULL,
	[Country] [int] NULL,
	[Inactive] [bit] NULL,
 CONSTRAINT [PK_Company] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- Countries
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Countries')
CREATE TABLE [dbo].[Countries](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[CountryCode] [nvarchar](20) NULL,
	[Name] [nvarchar](100) NULL,
	[IsoCode] [nvarchar](100) NULL,
 CONSTRAINT [PK_Countries] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Currencies
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Currencies')
CREATE TABLE [dbo].[Currencies](
	[IsoCode] [nvarchar](3) NOT NULL,
	[Name] [nvarchar](100) NULL,
	[DisplayFormat] [nvarchar](20) NULL,
	[Symbol] [nvarchar](10) NULL,
	[Country] [int] NULL,
	[HundredsName] [nvarchar](100) NULL,
	[TaxCode] [nvarchar](100) NULL,
	[AutoUpdate] [bit] NULL,
	[IsLocalCurrency] [bit] NULL,
	[IsForeingDefaultCurrency] [bit] NULL,
 CONSTRAINT [PK_Currencies] PRIMARY KEY CLUSTERED 
(
	[IsoCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Clients
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Clients')
CREATE TABLE [dbo].[Clients](
	[ID] [int] NOT NULL,
 CONSTRAINT [PK_Clients] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- CreditHistory
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CreditHistory')
CREATE TABLE [dbo].[CreditHistory](
	[ID] [int] IDENTITY(1,1) NOT NULL,
	[ClientId] [int] NOT NULL,
	[ClientName] [nvarchar](255) NULL,
	[ClientTaxId] [nvarchar](64) NULL,
	[OperationType] [nvarchar](32) NOT NULL,
	[InvoiceId] [int] NULL,
	[InvoiceNumber] [nvarchar](4000) NULL,
	[BillAmount] [float] NOT NULL DEFAULT 0,
	[CreditAmount] [float] NOT NULL DEFAULT 0,
	[CreditBefore] [float] NOT NULL DEFAULT 0,
	[CreditAfter] [float] NOT NULL DEFAULT 0,
	[OperatorId] [int] NULL,
	[OperatorName] [nvarchar](255) NULL,
	[Notes] [nvarchar](4000) NULL,
	[CreatedAt] [datetime2](0) NULL,
	[CreatedDate] [nvarchar](10) NULL,
	[CreatedTime] [nvarchar](8) NULL,
	[STOREId] [nvarchar](128) NULL,
	[TERMId] [nvarchar](128) NULL,
 CONSTRAINT [PK_CreditHistory] PRIMARY KEY CLUSTERED
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PrepaymentHistory
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrepaymentHistory')
CREATE TABLE [dbo].[PrepaymentHistory](
	[ID] [int] IDENTITY(1,1) NOT NULL,
	[ClientId] [int] NOT NULL,
	[ClientName] [nvarchar](255) NULL,
	[ClientTaxId] [nvarchar](64) NULL,
	[OperationType] [nvarchar](32) NOT NULL,
	[InvoiceId] [int] NULL,
	[InvoiceNumber] [nvarchar](4000) NULL,
	[BillAmount] [float] NOT NULL DEFAULT 0,
	[CreditAmount] [float] NOT NULL DEFAULT 0,
	[CreditBefore] [float] NOT NULL DEFAULT 0,
	[CreditAfter] [float] NOT NULL DEFAULT 0,
	[PaymentMethod] [nvarchar](64) NULL,
	[PaymentMethodType] [int] NULL,
	[PaymentResultId] [int] NULL,
	[OperatorId] [int] NULL,
	[OperatorName] [nvarchar](255) NULL,
	[Notes] [nvarchar](4000) NULL,
	[CreatedAt] [datetime2](0) NULL,
	[CreatedDate] [nvarchar](10) NULL,
	[CreatedTime] [nvarchar](8) NULL,
	[STOREId] [nvarchar](128) NULL,
	[TERMId] [nvarchar](128) NULL,
 CONSTRAINT [PK_PrepaymentHistory] PRIMARY KEY CLUSTERED
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- DeviceConfiguration
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'DeviceConfiguration')
CREATE TABLE [dbo].[DeviceConfiguration](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[DeviceId] [nvarchar](50) NULL,
	[DeviceName] [nvarchar](100) NULL,
	[DeviceType] [int] NULL,
	[IsActive] [bit] NULL,
	[WebSocketConfiguration] [int] NULL,
	[Location] [nvarchar](200) NULL,
	[OperatingSystem] [nvarchar](50) NULL,
	[AppVersion] [nvarchar](20) NULL,
	[LastConnection] [datetime] NULL,
	[Status] [int] NULL,
	[SupportsCardPayments] [bit] NULL,
	[SupportsCashPayments] [bit] NULL,
	[SupportsContactless] [bit] NULL,
	[MaxPaymentAmount] [money] NULL,
	[MacAddress] [nvarchar](17) NULL,
	[IpAddress] [nvarchar](45) NULL,
	[Notes] [nvarchar](500) NULL,
	[AutoAcceptPayments] [bit] NULL,
	[PaymentTimeout] [int] NULL,
 CONSTRAINT [PK_DeviceConfiguration] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- DiningArea
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'DiningArea')
CREATE TABLE [dbo].[DiningArea](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Description] [nvarchar](255) NULL,
	[IsActive] [bit] NULL,
	[Capacity] [int] NULL,
	[PriceList] [int] NULL,
 CONSTRAINT [PK_DiningArea] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ExchangeRate
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ExchangeRate')
CREATE TABLE [dbo].[ExchangeRate](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Currency] [nvarchar](3) NULL,
	[BuyingRate] [money] NULL,
	[PurchaseRate] [money] NULL,
	[Date] [datetime] NULL,
 CONSTRAINT [PK_ExchangeRate] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- GlobalOrderArticle
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'GlobalOrderArticle')
CREATE TABLE [dbo].[GlobalOrderArticle](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[GlobalState] [int] NULL,
	[ItemNo] [int] NULL,
	[ArticleName] [nvarchar](200) NULL,
	[DisplayName] [nvarchar](200) NULL,
	[UnitPrice] [money] NULL,
	[Quantity] [int] NULL,
	[Discount] [money] NULL,
	[DiscountType] [nvarchar](20) NULL,
	[DiscountValue] [money] NULL,
	[OriginalPrice] [money] NULL,
	[TaxAmount] [money] NULL,
	[ImageUrl] [nvarchar](500) NULL,
	[Barcode] [nvarchar](100) NULL,
	[ProductCode] [nvarchar](100) NULL,
	[IsMenu] [bit] NULL,
	[MenuDetailsJson] [nvarchar](max) NULL,
	[ModifiersJson] [nvarchar](max) NULL,
	[ExtrasJson] [nvarchar](max) NULL,
	[SpecialInstructions] [nvarchar](max) NULL,
	[CreatedAt] [datetime] NULL,
	[WeightQuantity] [money] NULL,
	[WeightUnitName] [nvarchar](20) NULL,
	[WeightDecimals] [int] NULL,
	[WeightUnitPrice] [money] NULL,
	[OrderGroup] [int] NULL,
	[OrderGroupStatus] [int] NULL,
	[ParkedTicketId] [int] NULL,
 CONSTRAINT [PK_GlobalOrderArticle] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- GlobalPayment
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'GlobalPayment')
CREATE TABLE [dbo].[GlobalPayment](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[GlobalState] [int] NULL,
	[Amount] [money] NULL,
	[PaymentMethod] [nvarchar](50) NULL,
	[InvoiceId] [nvarchar](100) NULL,
	[OperatorId] [int] NULL,
	[OperatorName] [nvarchar](100) NULL,
	[PaidAt] [datetime] NULL,
	[IsPartial] [bit] NULL,
	[TransactionRef] [nvarchar](100) NULL,
 CONSTRAINT [PK_GlobalPayment] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- GlobalState
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'GlobalState')
CREATE TABLE [dbo].[GlobalState](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[DeviceId] [nvarchar](100) NULL,
	[SessionId] [nvarchar](100) NULL,
	[OperatorId] [int] NULL,
	[OperatorName] [nvarchar](100) NULL,
	[CreatedAt] [datetime] NULL,
	[UpdatedAt] [datetime] NULL,
	[Status] [nvarchar](20) NULL,
	[SubTotal] [money] NULL,
	[TotalDiscount] [money] NULL,
	[TotalAmount] [money] NULL,
	[PaymentStatus] [nvarchar](20) NULL,
	[SplitMethod] [nvarchar](50) NULL,
	[NumberOfDivisions] [int] NULL,
	[SplitAmountsJson] [nvarchar](max) NULL,
	[CurrentPaymentIndex] [int] NULL,
	[TotalPaidAmount] [money] NULL,
	[TicketDiscountType] [nvarchar](20) NULL,
	[TicketDiscountValue] [money] NULL,
	[TicketDiscountReason] [nvarchar](500) NULL,
	[ClientId] [int] NULL,
	[ClientName] [nvarchar](255) NULL,
	[ClientTaxId] [nvarchar](64) NULL,
	[ClientAddress] [nvarchar](500) NULL,
	[ClientPhone] [nvarchar](64) NULL,
 CONSTRAINT [PK_GlobalState] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- AppState
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'AppState')
CREATE TABLE [dbo].[AppState](
	[ID] [int] IDENTITY(1,1) NOT NULL,
	[ActiveTurn] [int] NULL,
	[ActiveTurnAccountDate] [nvarchar](32) NULL,
	[IsDarkMode] [bit] NULL DEFAULT 0,
	[UsesTableName] [bit] NULL DEFAULT 0,
 CONSTRAINT [PK_AppState] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ParkedTicket
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ParkedTicket')
CREATE TABLE [dbo].[ParkedTicket](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[DeviceId] [nvarchar](100) NULL,
	[OperatorId] [int] NULL,
	[OperatorName] [nvarchar](100) NULL,
	[TotalAmount] [money] NULL,
	[CreatedAt] [datetime] NULL,
	[Comments] [nvarchar](500) NULL,
	[ClientOid] [nvarchar](100) NULL,
	[ClientName] [nvarchar](200) NULL,
	[ClientVATNumber] [nvarchar](50) NULL,
 CONSTRAINT [PK_ParkedTicket] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- InvoiceItemModifiers
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'InvoiceItemModifiers')
CREATE TABLE [dbo].[InvoiceItemModifiers](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[InvoiceItem] [int] NULL,
	[ModifierId] [int] NULL,
	[ModifierItemNo] [int] NULL,
	[ArticleGroupModifierId] [int] NULL,
	[ArticleGroupModifierDescription] [nvarchar](200) NULL,
	[Description] [nvarchar](200) NULL,
	[LongDescription] [nvarchar](1000) NULL,
	[ExtraPrice] [money] NULL,
	[IsDefault] [bit] NULL,
	[IsActive] [bit] NULL,
	[IsAvailable] [bit] NULL,
	[Notes] [nvarchar](500) NULL,
	[DisplayOrder] [int] NULL,
	[LinkedArticleId] [int] NULL,
	[LinkedArticleDescription] [nvarchar](200) NULL,
	[SourceCreatedDate] [datetime] NULL,
	[SourceLastModified] [datetime] NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
 CONSTRAINT [PK_InvoiceItemModifiers] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- InvoiceItems
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'InvoiceItems')
CREATE TABLE [dbo].[InvoiceItems](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ItemId] [int] NULL,
	[Invoice] [int] NULL,
	[ItemStatus] [int] NULL,
	[Description] [nvarchar](500) NULL,
	[Quantity] [money] NULL,
	[UnitOfMeasure] [nvarchar](50) NULL,
	[UnitPrice] [money] NULL,
	[DiscountPercentage] [money] NULL,
	[DiscountAmount] [money] NULL,
	[ArticleCode] [nvarchar](100) NULL,
	[TaxRate] [money] NULL,
	[TaxTypeId] [nvarchar](50) NULL,
	[TaxType] [nvarchar](100) NULL,
	[WeightQuantity] [money] NULL,
	[WeightUnitName] [nvarchar](32) NULL,
	[WeightDecimals] [int] NULL,
	[WeightUnitPrice] [money] NULL,
	[ModifiersApplyPerUnit] [bit] NOT NULL CONSTRAINT [DF_InvoiceItems_ModifiersApplyPerUnit] DEFAULT ((1)),
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
 CONSTRAINT [PK_InvoiceItems] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- InvoicePayments
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'InvoicePayments')
CREATE TABLE [dbo].[InvoicePayments](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Invoice] [int] NULL,
	[PaymentResult] [int] NULL,
	[Amount] [money] NULL,
	[PaymentDate] [datetime] NULL,
	[Notes] [nvarchar](500) NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
 CONSTRAINT [PK_InvoicePayments] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- InvoiceRelations
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'InvoiceRelations')
CREATE TABLE [dbo].[InvoiceRelations](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[RelationId] [int] NULL,
	[Invoice] [int] NULL,
	[RelatedInvoiceId] [int] NULL,
	[RelatedInvoiceNumber] [nvarchar](50) NULL,
	[RelationType] [int] NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
 CONSTRAINT [PK_InvoiceRelations] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Invoices
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Invoices')
CREATE TABLE [dbo].[Invoices](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[InvoiceId] [int] NULL,
	[Series] [nvarchar](50) NULL,
	[InvoiceNumber] [nvarchar](50) NULL,
	[InvoiceType] [int] NULL,
	[InvoiceStatus] [int] NULL,
	[IssueDate] [datetime] NULL,
	[TaxDate] [datetime] NULL,
	[CurrencyId] [nvarchar](10) NULL,
	[ExchangeRate] [money] NULL,
	[Description] [nvarchar](500) NULL,
	[Comments] [nvarchar](1000) NULL,
	[CompanyId] [nvarchar](50) NULL,
	[CompanyVATNumber] [nvarchar](50) NULL,
	[CompanyLegalName] [nvarchar](200) NULL,
	[CompanyAddress] [nvarchar](500) NULL,
	[ClientId] [nvarchar](50) NULL,
	[ClientVATNumber] [nvarchar](50) NULL,
	[ClientName] [nvarchar](200) NULL,
	[ClientAddress] [nvarchar](500) NULL,
	[PointOfSalesId] [nvarchar](50) NULL,
	[Subtotal] [money] NULL,
	[Discounts] [money] NULL,
	[TaxableBase] [money] NULL,
	[Total] [money] NULL,
	[Company] [int] NULL,
	[Client] [int] NULL,
	[PointOfSales] [int] NULL,
	[Currency] [nvarchar](3) NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
	[AccountDate] [date] NULL,
	[Turn] [int] NULL,
 CONSTRAINT [PK_Invoices] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- InvoiceTaxes
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'InvoiceTaxes')
CREATE TABLE [dbo].[InvoiceTaxes](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TaxId] [int] NULL,
	[Invoice] [int] NULL,
	[TaxTypeId] [nvarchar](50) NULL,
	[TaxType] [nvarchar](100) NULL,
	[TaxRate] [money] NULL,
	[TaxBase] [money] NULL,
	[TaxAmount] [money] NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
 CONSTRAINT [PK_InvoiceTaxes] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ProductItem
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ProductItem')
CREATE TABLE [dbo].[ProductItem](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ProductCode] [nvarchar](100) NULL,
	[Article] [int] NULL,
	[Barcode] [nvarchar](100) NULL,
	[Description] [nvarchar](100) NULL,
	[Category] [int] NULL,
	[Quantity] [money] NULL,
	[Image] [varbinary](max) NULL,
	[ImageName] [nvarchar](100) NULL,
	[Inactive] [bit] NULL,
	[Order] [int] NULL,
	[Discontinued] [bit] NULL,
	[SalePrice] [money] NULL,
	[Tax] [int] NULL,
	[TaxCategory] [int] NULL,
 CONSTRAINT [PK_ProductItem] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- Menu
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Menu')
CREATE TABLE [dbo].[Menu](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[MenuNo] [int] NULL,
	[Description] [nvarchar](255) NULL,
	[IsActive] [bit] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[ProductItem] [int] NULL,
	[KitchenPrinter] [int] NULL,
	[KitchenPrinterGroup] [int] NULL,
	[PrintSeparated] [bit] NULL,
 CONSTRAINT [PK_Menu] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Promotion
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Promotion')
CREATE TABLE [dbo].[Promotion](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](200) NOT NULL,
	[IsActive] [bit] NOT NULL DEFAULT 1,
	[Priority] [int] NOT NULL DEFAULT 0,
	[StartsAt] [datetime] NULL,
	[EndsAt] [datetime] NULL,
	[TriggerMode] [nvarchar](30) NOT NULL DEFAULT N'automatic',
	[Code] [nvarchar](100) NULL,
	[Stackable] [bit] NOT NULL DEFAULT 0,
	[MinimumQuantity] [int] NOT NULL DEFAULT 1,
	[MinimumAmount] [float] NOT NULL DEFAULT 0,
	[BenefitType] [nvarchar](30) NOT NULL,
	[BenefitValue] [float] NOT NULL DEFAULT 0,
	[BuyQuantity] [int] NOT NULL DEFAULT 0,
	[PayQuantity] [int] NOT NULL DEFAULT 0,
	[MaxApplications] [int] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_Promotion] PRIMARY KEY CLUSTERED
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PromotionTarget
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PromotionTarget')
CREATE TABLE [dbo].[PromotionTarget](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Promotion] [int] NOT NULL,
	[TargetType] [nvarchar](30) NOT NULL,
	[TargetId] [int] NOT NULL,
 CONSTRAINT [PK_PromotionTarget] PRIMARY KEY CLUSTERED
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PromotionQrCoupon
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PromotionQrCoupon')
CREATE TABLE [dbo].[PromotionQrCoupon](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Code] [nvarchar](120) NOT NULL,
	[Promotion] [int] NULL,
	[SourceInvoice] [int] NULL,
	[SourceInvoiceItem] [int] NULL,
	[EntryArticle] [int] NULL,
	[TicketText] [nvarchar](200) NULL,
	[MaxDiscountAmount] [float] NOT NULL DEFAULT 0,
	[Status] [nvarchar](30) NOT NULL DEFAULT N'issued',
	[IssuedAt] [datetime] NOT NULL DEFAULT GETDATE(),
	[ExpiresAt] [datetime] NULL,
	[ReservedInvoice] [int] NULL,
	[ReservedAt] [datetime] NULL,
	[RedeemedInvoice] [int] NULL,
	[RedeemedAt] [datetime] NULL,
	[RedeemedTERMId] [nvarchar](100) NULL,
	[RedeemedOperatorId] [int] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_PromotionQrCoupon] PRIMARY KEY CLUSTERED
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UX_PromotionQrCoupon_Code] UNIQUE NONCLUSTERED
(
	[Code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- MenuItem
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'MenuItem')
CREATE TABLE [dbo].[MenuItem](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ItemNo] [bigint] NULL,
	[Description] [nvarchar](255) NULL,
	[Text1] [nvarchar](500) NULL,
	[Text2] [nvarchar](500) NULL,
	[Order] [int] NULL,
	[OrderRecom] [int] NULL,
	[Price] [money] NULL,
	[ExtraPrice] [money] NULL,
	[Visible] [bit] NULL,
	[Finisher] [bit] NULL,
	[Status] [int] NULL,
	[MenuPlate] [int] NULL,
	[ProductItem] [int] NULL,
 CONSTRAINT [PK_MenuItem] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- MenuItemMedia
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'MenuItemMedia')
CREATE TABLE [dbo].[MenuItemMedia](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Title] [nvarchar](255) NULL,
	[Url] [nvarchar](500) NULL,
	[MediaType] [nvarchar](50) NULL,
	[MediaData] [varbinary](max) NULL,
	[MenuItem] [int] NULL,
 CONSTRAINT [PK_MenuItemMedia] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- MenuItemMenuItems_AllergenArticleAllergens
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'MenuItemMenuItems_AllergenArticleAllergens')
CREATE TABLE [dbo].[MenuItemMenuItems_AllergenArticleAllergens](
	[ArticleAllergens] [int] NULL,
	[MenuItems] [int] NULL,
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
 CONSTRAINT [PK_MenuItemMenuItems_AllergenArticleAllergens] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- MenuItemMenuItems_ArticleGroupModifierArticleGroupModifiers
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'MenuItemMenuItems_ArticleGroupModifierArticleGroupModifiers')
CREATE TABLE [dbo].[MenuItemMenuItems_ArticleGroupModifierArticleGroupModifiers](
	[ArticleGroupModifiers] [int] NULL,
	[MenuItems] [int] NULL,
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
 CONSTRAINT [PK_MenuItemMenuItems_ArticleGroupModifierArticleGroupModifiers] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- MenuPlate
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'MenuPlate')
CREATE TABLE [dbo].[MenuPlate](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[MenuPlateNo] [int] NULL,
	[Description] [nvarchar](255) NULL,
	[Minimum] [int] NULL,
	[Maximum] [int] NULL,
	[PlateOrder] [int] NULL,
	[Menu] [int] NULL,
	[OrderGroup] [int] NULL,
 CONSTRAINT [PK_MenuPlate] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- OrderArticle
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'OrderArticle')
CREATE TABLE [dbo].[OrderArticle](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ArticleName] [nvarchar](255) NULL,
	[DisplayName] [nvarchar](255) NULL,
	[Quantity] [int] NULL,
	[UnitPrice] [money] NULL,
	[OriginalPrice] [money] NULL,
	[DiscountType] [nvarchar](20) NULL,
	[DiscountValue] [money] NULL,
	[DiscountAmount] [money] NULL,
	[TaxAmount] [money] NULL,
	[TaxRate] [money] NULL,
	[TaxTypeId] [nvarchar](50) NULL,
	[SpecialInstructions] [nvarchar](500) NULL,
	[Category] [nvarchar](100) NULL,
	[ImageUrl] [nvarchar](500) NULL,
	[Barcode] [nvarchar](100) NULL,
	[IsMenu] [bit] NULL,
	[ItemNo] [int] NULL,
	[MenuDetailsJson] [nvarchar](max) NULL,
	[ModifiersJson] [nvarchar](max) NULL,
	[WeightQuantity] [money] NULL,
	[WeightUnitName] [nvarchar](32) NULL,
	[WeightDecimals] [int] NULL,
	[WeightUnitPrice] [money] NULL,
	[AddedAt] [datetime] NULL,
	[LastModifiedAt] [datetime] NULL,
	[Order] [int] NULL,
	[MenuItem] [int] NULL,
	[KitchenTicketPrinted] [bit] NULL DEFAULT 0,
	[KitchenTicketPrintedQuantity] [int] NULL DEFAULT 0,
	[OrderGroup] [int] NULL,
	[OrderGroupStatus] [int] NULL,
 CONSTRAINT [PK_OrderArticle] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- OrderGroup
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'OrderGroup')
CREATE TABLE [dbo].[OrderGroup](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[IsActive] [bit] NULL,
 CONSTRAINT [PK_OrderGroup] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- OrderGroupStatus
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'OrderGroupStatus')
CREATE TABLE [dbo].[OrderGroupStatus](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[IsActive] [bit] NULL,
 CONSTRAINT [PK_OrderGroupStatus] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PaymentMethods
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PaymentMethods')
CREATE TABLE [dbo].[PaymentMethods](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](100) NULL,
	[Currency] [nvarchar](3) NULL,
	[PaymentMethodType] [int] NULL,
	[View] [nvarchar](100) NULL,
	[Inactive] [bit] NULL,
 CONSTRAINT [PK_PaymentMethods] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PaymentRequest
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PaymentRequest')
CREATE TABLE [dbo].[PaymentRequest](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[RequestId] [nvarchar](50) NULL,
	[Amount] [money] NULL,
	[Currency] [nvarchar](3) NULL,
	[Description] [nvarchar](255) NULL,
	[ReceiptId] [int] NULL,
	[Status] [int] NULL,
	[CreatedAt] [datetime] NULL,
	[SentAt] [datetime] NULL,
	[CompletedAt] [datetime] NULL,
	[DeviceId] [nvarchar](100) NULL,
	[DeviceConfiguration] [int] NULL,
	[ErrorMessage] [nvarchar](max) NULL,
	[TransactionReference] [nvarchar](100) NULL,
	[PaymentMethodType] [int] NULL,
	[TimeoutSeconds] [int] NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
 CONSTRAINT [PK_PaymentRequest] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- PaymentResult
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PaymentResult')
CREATE TABLE [dbo].[PaymentResult](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[PaymentRequest] [int] NULL,
	[Success] [bit] NULL,
	[Amount] [money] NULL,
	[TransactionReference] [nvarchar](100) NULL,
	[AuthorizationCode] [nvarchar](50) NULL,
	[PaymentMethodType] [int] NULL,
	[CardNumber] [nvarchar](20) NULL,
	[CardType] [nvarchar](50) NULL,
	[Timestamp] [datetime] NULL,
	[ErrorCode] [nvarchar](50) NULL,
	[ErrorMessage] [nvarchar](max) NULL,
	[DeviceId] [nvarchar](100) NULL,
	[Tip] [money] NULL,
	[ReceiptData] [nvarchar](max) NULL,
	[AmountReceived] [money] NULL,
	[AmountChange] [money] NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
	[AccountDate] [date] NULL,
	[Turn] [int] NULL,
 CONSTRAINT [PK_PaymentResult] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- PaymentState
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PaymentState')
CREATE TABLE [dbo].[PaymentState](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TableNumber] [int] NULL,
	[SplitMethod] [int] NULL,
	[NumberOfDivisions] [int] NULL,
	[TotalAmount] [money] NULL,
	[SplitAmounts] [nvarchar](max) NULL,
	[CurrentPaymentIndex] [int] NULL,
	[TotalPaidAmount] [money] NULL,
	[Payments] [nvarchar](max) NULL,
	[OriginalArticlesSnapshotJson] [nvarchar](max) NULL,
	[Status] [int] NULL,
	[CreatedAt] [datetime] NULL,
	[UpdatedAt] [datetime] NULL,
 CONSTRAINT [PK_PaymentState] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- PaymentTerms
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PaymentTerms')
CREATE TABLE [dbo].[PaymentTerms](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](100) NULL,
	[Days] [int] NULL,
	[Type] [int] NULL,
	[Installments] [int] NULL,
	[Inactive] [int] NULL,
	[Automatic] [bit] NULL,
	[Currency] [nvarchar](3) NULL,
	[PaymentMethod] [int] NULL,
	[Comments] [nvarchar](100) NULL,
 CONSTRAINT [PK_PaymentTerms] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PlateLanguage
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PlateLanguage')
CREATE TABLE [dbo].[PlateLanguage](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](255) NULL,
	[Language] [nvarchar](10) NULL,
	[MenuPlate] [int] NULL,
 CONSTRAINT [PK_PlateLanguage] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PointOfSales
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PointOfSales')
CREATE TABLE [dbo].[PointOfSales](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[PosSerie] [nvarchar](100) NULL,
	[Company] [int] NULL,
	[CashSales] [bit] NULL,
	[CreditSales] [bit] NULL,
	[Inactive] [bit] NULL,
	[ZeroPad] [int] NULL,
	[DocumentsNote] [nvarchar](100) NULL,
	[TaxFree] [bit] NULL,
	[TaxAgentId] [int] NULL,
	[IsDefaultPOS] [bit] NULL,

 CONSTRAINT [PK_PointOfSales] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PriceItem
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PriceItem')
CREATE TABLE [dbo].[PriceItem](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](255) NULL,
	[Price] [money] NULL,
	[Currency] [nvarchar](10) NULL,
	[IsDefault] [bit] NULL,
	[MenuItem] [int] NULL,
 CONSTRAINT [PK_PriceItem] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PriceList
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PriceList')
CREATE TABLE [dbo].[PriceList](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Description] [nvarchar](500) NULL,
	[IsActive] [bit] NULL,
	[ValidFrom] [datetime] NULL,
	[ValidTo] [datetime] NULL,
	[CreatedAt] [datetime] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_PriceList] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PriceListItem
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PriceListItem')
CREATE TABLE [dbo].[PriceListItem](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[PriceList] [int] NULL,
	[ProductItem] [int] NULL,
	[Currency] [nvarchar](3) NULL,
	[Price] [money] NULL,
	[IsDefault] [bit] NULL,
	[IsActive] [bit] NULL,
	[CreatedAt] [datetime] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_PriceListItem] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Prices
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Prices')
CREATE TABLE [dbo].[Prices](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ProductItem] [int] NULL,
	[Currency] [nvarchar](3) NULL,
	[UnitPrice] [money] NULL,
	[Discount] [float] NULL,
	[DueDate] [datetime] NULL,
 CONSTRAINT [PK_Prices] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PrinterConfiguration
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrinterConfiguration')
CREATE TABLE [dbo].[PrinterConfiguration](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[PrinterModel] [int] NULL,
	[ConnectionType] [int] NULL,
	[IpAddress] [nvarchar](45) NULL,
	[Port] [int] NULL,
	[ComPort] [nvarchar](20) NULL,
	[BaudRate] [int] NULL DEFAULT 115200,
	[UsbPrinterName] [nvarchar](200) NULL,
	[IsActive] [bit] NULL,
	[Timeout] [int] NULL,
	[Usage] [int] NULL,
	[Description] [nvarchar](255) NULL,
	[SupportsCutting] [bit] NULL,
	[SupportsLogo] [bit] NULL,
	[BuzzerCommand] [nvarchar](255) NULL,
	[CharactersPerLine] [int] NULL,
	[CommandLanguage] [int] NULL DEFAULT 0,
	[Group] [int] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_PrinterConfiguration] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PrinterGroup
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrinterGroup')
CREATE TABLE [dbo].[PrinterGroup](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Description] [nvarchar](255) NULL,
 CONSTRAINT [PK_PrinterGroup] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PrinterGroupPrinterConfiguration
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrinterGroupPrinterConfiguration')
CREATE TABLE [dbo].[PrinterGroupPrinterConfiguration](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[PrinterGroup] [int] NULL,
	[PrinterConfiguration] [int] NULL,
 CONSTRAINT [PK_PrinterGroupPrinterConfiguration] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- KitchenMonitorGroup
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'KitchenMonitorGroup')
CREATE TABLE [dbo].[KitchenMonitorGroup](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Description] [nvarchar](255) NULL,
 CONSTRAINT [PK_KitchenMonitorGroup] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- KitchenMonitorGroupDeviceConfiguration
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'KitchenMonitorGroupDeviceConfiguration')
CREATE TABLE [dbo].[KitchenMonitorGroupDeviceConfiguration](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[KitchenMonitorGroup] [int] NULL,
	[DeviceConfiguration] [int] NULL,
 CONSTRAINT [PK_KitchenMonitorGroupDeviceConfiguration] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- PrintJob
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrintJob')
CREATE TABLE [dbo].[PrintJob](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Timestamp] [datetime] NULL,
	[Printer] [int] NULL,
	[Status] [int] NULL,
	[DocumentType] [nvarchar](50) NULL,
	[DocumentId] [nvarchar](50) NULL,
	[ErrorMessage] [nvarchar](max) NULL,
	[RetryCount] [int] NULL,
	[Content] [nvarchar](max) NULL,
 CONSTRAINT [PK_PrintJob] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- GroceryLabelTask
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'GroceryLabelTask')
CREATE TABLE [dbo].[GroceryLabelTask](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Article] [int] NOT NULL,
	[ProductItem] [int] NULL,
	[ProductCode] [nvarchar](80) NULL,
	[Description] [nvarchar](255) NULL,
	[Barcode] [nvarchar](80) NULL,
	[EanCode] [nvarchar](100) NULL,
	[Price] [decimal](18, 4) NULL DEFAULT 0,
	[UnitName] [nvarchar](50) NULL,
	[UnitPrice] [decimal](18, 4) NULL,
	[Copies] [int] NULL DEFAULT 1,
	[TemplateKey] [nvarchar](80) NULL DEFAULT N'shelf_compact',
	[Printer] [int] NULL,
	[Status] [int] NULL DEFAULT 0,
	[GenerationType] [int] NULL DEFAULT 0,
	[SourceReason] [nvarchar](120) NULL,
	[CreatedAt] [datetime2](3) NULL,
	[UpdatedAt] [datetime2](3) NULL,
	[PrintedAt] [datetime2](3) NULL,
	[ErrorMessage] [nvarchar](1000) NULL,
	[RetryCount] [int] NULL DEFAULT 0,
	[PrintJob] [int] NULL,
 CONSTRAINT [PK_GroceryLabelTask] PRIMARY KEY CLUSTERED
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- GroceryLabelTemplate
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'GroceryLabelTemplate')
CREATE TABLE [dbo].[GroceryLabelTemplate](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TemplateKey] [nvarchar](100) NOT NULL,
	[Name] [nvarchar](200) NOT NULL,
	[Description] [nvarchar](500) NULL,
	[BaseTemplateKey] [nvarchar](100) NOT NULL DEFAULT N'shelf_compact',
	[WidthMm] [float] NULL DEFAULT 58,
	[HeightMm] [float] NULL DEFAULT 35,
	[Dpi] [int] NULL DEFAULT 203,
	[DefaultCopies] [int] NULL DEFAULT 1,
	[FieldsJson] [nvarchar](max) NULL,
	[IsActive] [bit] NOT NULL DEFAULT 1,
	[IsBuiltIn] [bit] NOT NULL DEFAULT 0,
	[CreatedAt] [datetime2](7) NULL,
	[UpdatedAt] [datetime2](7) NULL,
 CONSTRAINT [PK_GroceryLabelTemplate] PRIMARY KEY CLUSTERED
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- ReasonText
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ReasonText')
CREATE TABLE [dbo].[ReasonText](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Type] [int] NULL,
	[Text] [nvarchar](100) NULL,
	[IsActive] [bit] NULL,
	[Order] [int] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_ReasonText] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ReasonTextType
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ReasonTextType')
CREATE TABLE [dbo].[ReasonTextType](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](100) NULL,
	[IsActive] [bit] NULL,
	[Order] [int] NULL,
 CONSTRAINT [PK_ReasonTextType] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- RefundRequest
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RefundRequest')
CREATE TABLE [dbo].[RefundRequest](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[RequestId] [nvarchar](50) NULL,
	[Amount] [money] NULL,
	[Currency] [nvarchar](3) NULL,
	[Description] [nvarchar](255) NULL,
	[OriginalTransactionId] [nvarchar](100) NULL,
	[ReceiptId] [int] NULL,
	[Status] [int] NULL,
	[CreatedAt] [datetime] NULL,
	[SentAt] [datetime] NULL,
	[CompletedAt] [datetime] NULL,
	[DeviceId] [nvarchar](100) NULL,
	[DeviceConfiguration] [int] NULL,
	[ErrorMessage] [nvarchar](max) NULL,
	[TransactionReference] [nvarchar](100) NULL,
	[PaymentMethodType] [int] NULL,
	[TimeoutSeconds] [int] NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
 CONSTRAINT [PK_RefundRequest] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- RefundResult
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RefundResult')
CREATE TABLE [dbo].[RefundResult](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[RefundRequest] [int] NULL,
	[Success] [bit] NULL,
	[Amount] [money] NULL,
	[TransactionReference] [nvarchar](100) NULL,
	[AuthorizationCode] [nvarchar](50) NULL,
	[PaymentMethodType] [int] NULL,
	[CardNumber] [nvarchar](20) NULL,
	[CardType] [nvarchar](50) NULL,
	[Timestamp] [datetime] NULL,
	[ErrorCode] [nvarchar](50) NULL,
	[ErrorMessage] [nvarchar](max) NULL,
	[DeviceId] [nvarchar](100) NULL,
	[ReceiptData] [nvarchar](max) NULL,
	[STOREId] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
 CONSTRAINT [PK_RefundResult] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- RestaurantTable
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RestaurantTable')
CREATE TABLE [dbo].[RestaurantTable](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TableNumber] [int] NULL,
	[TableName] [nvarchar](100) NULL,
	[Status] [int] NULL,
	[OccupiedSince] [datetime] NULL,
	[AssignedServer] [nvarchar](100) NULL,
	[BillAmount] [money] NULL,
	[PaymentStatus] [int] NULL,
	[InfoClient] [int] NULL,
	[ClientId] [int] NULL,
	[ClientName] [nvarchar](200) NULL,
	[ClientVATNumber] [nvarchar](50) NULL,
	[ClientAddress] [nvarchar](500) NULL,
	[ClientPhone] [nvarchar](50) NULL,
	[TableShape] [int] NULL,
	[MaxGuests] [int] NULL,
	[CurrentGuests] [int] NULL,
	[TableColor] [nvarchar](20) NULL,
	[PositionX] [float] NULL,
	[PositionY] [float] NULL,
	[Width] [float] NULL,
	[Height] [float] NULL,
	[IsVisible] [bit] NULL,
	[IsProforma] [bit] NULL,
	[DiscountType] [nvarchar](20) NULL,
	[DiscountValue] [money] NULL,
	[DiscountReason] [nvarchar](500) NULL,
	[ModifiedSince] [datetime] NULL,
	[ParentTable] [int] NULL,
	[SubtableNumber] [int] NULL,
	[TotalSubtables] [int] NULL,
	[JoinedToTableId] [int] NULL,
	[JoinedTableIds] [nvarchar](500) NULL,
	[IsJoinedTable] [bit] NULL,
	[IsPrimaryJoinedTable] [bit] NULL,
	[JoinGroupId] [nvarchar](50) NULL,
	[JoinedAt] [datetime] NULL,
	[DiningArea] [int] NULL,
	[TipPercentage] [decimal](18,2) NULL,
	[KitchenNote] [nvarchar](1000) NULL,
	[BlockedByTERMId] [nvarchar](100) NULL,
	[BlockedAt] [datetime] NULL,
 CONSTRAINT [PK_RestaurantTable] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- TableSession
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TableSession')
CREATE TABLE [dbo].[TableSession](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TableNum] [int] NOT NULL,
	[OpenDate] [datetime] NOT NULL,
	[CloseDate] [datetime] NOT NULL,
	[OccupationTime] [int] NOT NULL,
	[TotalInvoiced] [decimal](18,2) NOT NULL DEFAULT 0,
	[TotalCost] [decimal](18,2) NOT NULL DEFAULT 0,
	[Diners] [int] NULL,
	[DiningAreaId] [int] NULL,
	[DiningAreaName] [nvarchar](100) NULL,
	[ArticlesNum] [int] NOT NULL DEFAULT 0,
	[TicketCount] [int] NOT NULL DEFAULT 1,
	[DiscountAmount] [decimal](18,2) NULL DEFAULT 0,
	[OperatorId] [int] NULL,
	[OperatorName] [nvarchar](100) NULL,
	[TERMId] [nvarchar](100) NULL,
	[STOREId] [nvarchar](100) NULL,
	[CreatedAt] [datetime] NOT NULL,
	[AccountDate] [date] NULL,
	[Turn] [int] NOT NULL DEFAULT 1,
 CONSTRAINT [PK_TableSession] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- States
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'States')
CREATE TABLE [dbo].[States](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[StateCode] [nvarchar](20) NULL,
	[Name] [nvarchar](100) NULL,
	[Country] [int] NULL,
 CONSTRAINT [PK_States] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- TableOrder
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TableOrder')
CREATE TABLE [dbo].[TableOrder](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[OrderNumber] [nvarchar](50) NULL,
	[Status] [int] NULL,
	[Priority] [int] NULL,
	[OrderDate] [datetime] NULL,
	[EstimatedDeliveryTime] [datetime] NULL,
	[ActualDeliveryTime] [datetime] NULL,
	[ClientName] [nvarchar](100) NULL,
	[SpecialInstructions] [nvarchar](500) NULL,
	[TotalAmount] [money] NULL,
	[TaxAmount] [money] NULL,
	[DiscountAmount] [money] NULL,
	[WaiterName] [nvarchar](100) NULL,
	[CreatedAt] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[KitchenTicketPrinted] [bit] NULL,
	[Table] [int] NULL,
	[SubTableId] [int] NULL,
 CONSTRAINT [PK_TableOrder] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- RestaurantSubTable
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RestaurantSubTable')
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RestaurantSubTable')
BEGIN
CREATE TABLE [dbo].[RestaurantSubTable](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ParentTableId] [int] NOT NULL,
	[SubtableNumber] [int] NOT NULL,
	[TableNumber] [int] NULL,
	[TableName] [nvarchar](200) NULL,
	[Status] [int] NULL DEFAULT 0,
	[CurrentGuests] [int] NULL DEFAULT 0,
	[AssignedServer] [nvarchar](200) NULL,
	[BillAmount] [decimal](18,2) NULL DEFAULT 0,
	[PaymentStatus] [int] NULL DEFAULT 0,
	[OccupiedSince] [datetime] NULL,
	[CurrentOrderId] [int] NULL,
	[KitchenNote] [nvarchar](1000) NULL,
	[BlockedByTERMId] [nvarchar](100) NULL,
	[BlockedAt] [datetime] NULL,
	[ModifiedSince] [datetime] NULL,
 CONSTRAINT [PK_RestaurantSubTable] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
END
GO
-- TableReservation
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TableReservation')
CREATE TABLE [dbo].[TableReservation](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ReservationNumber] [nvarchar](50) NULL,
	[ClientName] [nvarchar](100) NULL,
	[ClientPhone] [nvarchar](20) NULL,
	[ClientEmail] [nvarchar](100) NULL,
	[ReservationDate] [datetime] NULL,
	[ReservationTime] [datetime] NULL,
	[PartySize] [int] NULL,
	[SpecialRequests] [nvarchar](500) NULL,
	[IsConfirmed] [bit] NULL,
	[IsCancelled] [bit] NULL,
	[CreatedDate] [datetime] NULL,
	[Table] [int] NULL,
	[Source] [nvarchar](50) NULL,
	[ExternalId] [nvarchar](100) NULL,
	[DurationMinutes] [int] NULL,
 CONSTRAINT [PK_TableReservation] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- TaxCategories
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TaxCategories')
CREATE TABLE [dbo].[TaxCategories](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Description] [nvarchar](100) NULL,
	[PriceIncludesVAT] [bit] NULL,
	[Subtype] [nvarchar](1) NULL,
	[Inactive] [bit] NULL,
	[without_net] [bit] NULL,
	[abrev] [nvarchar](5) NULL,
	[TaxAgencyCode] [int] NULL,
 CONSTRAINT [PK_TaxCategories] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- TaxRates
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TaxRates')
CREATE TABLE [dbo].[TaxRates](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Rate] [int] NULL,
	[AmountFrom] [money] NULL,
	[AmountTo] [money] NULL,
	[isAccumulated] [bit] NULL,
	[TaxableItemType] [int] NULL,
	[GetRateFromTable] [nvarchar](100) NULL,
	[GetRateFromWS] [nvarchar](100) NULL,
 CONSTRAINT [PK_TaxRates] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- TaxTypes
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TaxTypes')
CREATE TABLE [dbo].[TaxTypes](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Rate] [money] NULL,
	[TaxSubType] [int] NULL,
	[BaseVatTax] [int] NULL,
	[Inactive] [bit] NULL,
	[TaxAgencyCode] [nvarchar](100) NULL,
	[IsVAT] [bit] NULL,
	[IsVATDefault] [bit] NULL,
	[IsGrossIncome] [bit] NULL,
	[SumTax] [bit] NULL,
 CONSTRAINT [PK_TaxTypes] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- TaxTypesTaxes_TaxCategoriesCategories
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TaxTypesTaxes_TaxCategoriesCategories')
CREATE TABLE [dbo].[TaxTypesTaxes_TaxCategoriesCategories](
	[Categories] [int] NULL,
	[Taxes] [int] NULL,
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
 CONSTRAINT [PK_TaxTypesTaxes_TaxCategoriesCategories] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Configuration
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Configuration')
CREATE TABLE [dbo].[Configuration](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TERMId] [nvarchar](50) NULL,
	[TPVName] [nvarchar](100) NULL,
	[Location] [nvarchar](200) NULL,
	[IsActive] [bit] NULL,
	[VerifactuURL] [nvarchar](500) NULL,
	[PaymentDeviceID] [nvarchar](100) NULL,
	[PrinterName] [nvarchar](100) NULL,
	[VerifactuApikey] [nvarchar](1500) NULL,
	[TerminalId] [nvarchar](50) NULL,
	[CashierName] [nvarchar](100) NULL,
	[MaxTransactionAmount] [money] NULL,
	[AllowCashPayments] [bit] NULL,
	[AllowCardPayments] [bit] NULL,
	[RequireClientInfo] [bit] NULL,
	[AutoOpenCashDrawer] [bit] NULL,
	[TaxRegion] [nvarchar](50) NULL,
	[CompanyTaxId] [nvarchar](50) NULL,
	[Status] [int] NULL,
	[LastUpdate] [datetime] NULL,
	[Notes] [nvarchar](1000) NULL,
	[ScreensaverType] [int] NULL,
	[ScreensaverMinutes] [int] NULL,
	[NumDiners] [int] NULL,
	[Company] [int] NULL,
	[PointOfSales] [int] NULL,
	[LandscapeMode] [bit] NOT NULL DEFAULT 1,
	[LockOrientation] [bit] NOT NULL DEFAULT 1,
	[OperationType] [int] NULL,
	[ServerIP] [nvarchar](50) NULL,
	[LastModified] [datetime] NULL,
	[Series_prefix_F2] [nvarchar](20) NULL,
	[Series_prefix_F1] [nvarchar](20) NULL,
	[Logo_Cliente_image] [varbinary](max) NULL,
	[Logo_cliente_base64] [nvarchar](max) NULL,
	[Logo_cliente_filename] [nvarchar](255) NULL,
	[CentralPort] [int] NULL,
	[CentralApiKey] [nvarchar](256) NULL,
	[CentralUseHttps] [bit] NOT NULL DEFAULT 1,
	[TerminalPagoActive] [bit] NOT NULL DEFAULT 0,
	[STOREId] [nvarchar](100) NULL,
	[AccountDateHour] [int] NULL,
	[TurnConfigJson] [nvarchar](max) NULL,
	[OperatorConfigJson] [nvarchar](max) NULL,
	[RestaurantConfigJson] [nvarchar](max) NULL,
	[FullScreen] [bit] NULL,
	[ImagesInArticles] [bit] NOT NULL DEFAULT 0,
	[TicketDesignConfigJson] [nvarchar](max) NULL,
	[MobileTpvLayoutMode] [int] NOT NULL DEFAULT 0,
 CONSTRAINT [PK_Configuration] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- ConfigurationKiosk
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ConfigurationKiosk')
CREATE TABLE [dbo].[ConfigurationKiosk](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[OrderHere] [bit] NOT NULL DEFAULT 1,
	[TakeAway] [bit] NOT NULL DEFAULT 1,
	[PayTpv] [bit] NOT NULL DEFAULT 0,
	[PayHere] [bit] NOT NULL DEFAULT 0,
	[PayCashlogy] [bit] NOT NULL DEFAULT 0,
	[SpanishLanguage] [bit] NOT NULL DEFAULT 1,
	[CatalanLanguage] [bit] NOT NULL DEFAULT 0,
	[EnglishLanguage] [bit] NOT NULL DEFAULT 0,
	[FrenchLanguage] [bit] NOT NULL DEFAULT 0,
	[GermanLanguage] [bit] NOT NULL DEFAULT 0,
	[ActiveLanguage] [int] NULL DEFAULT 1,
	[SpanishImage] [nvarchar](500) NULL,
	[CatalanImage] [nvarchar](500) NULL,
	[EnglishImage] [nvarchar](500) NULL,
	[FrenchImage] [nvarchar](500) NULL,
	[GermanImage] [nvarchar](500) NULL,
	[InactivityDuration] [int] NULL DEFAULT 60,
	[InactivityAfterPayDuration] [int] NULL DEFAULT 10,
	[GridMinimized] [bit] NOT NULL DEFAULT 0,
	[SidenavLoop] [bit] NOT NULL DEFAULT 1,
	[ClientQR] [bit] NOT NULL DEFAULT 0,
	[ActiveScanner] [bit] NOT NULL DEFAULT 0,
	[LangToNextPage] [bit] NOT NULL DEFAULT 0,
	[AllergenConfig] [nvarchar](max) NULL,
	[TermNo] [int] NULL,
	[ProfitCenterOrderHere] [int] NULL,
	[ProfitCenterTakeAway] [int] NULL,
	[LargeLogoImage] [nvarchar](500) NULL,
	[SmallLogoImage] [nvarchar](500) NULL,
	[TakeAwayImage] [nvarchar](500) NULL,
	[OrderHereImage] [nvarchar](500) NULL,
	[CancelOrderImage] [nvarchar](500) NULL,
	[InactivityImage] [nvarchar](500) NULL,
	[ArticleAddedImage] [nvarchar](500) NULL,
	[PayHereImage] [nvarchar](500) NULL,
	[PayTpvImage] [nvarchar](500) NULL,
	[PayCashlogyImage] [nvarchar](500) NULL,
	[ContactlessLogoImage] [nvarchar](500) NULL,
	[PaymentErrorImage] [nvarchar](500) NULL,
	[MainDepartmentImage] [nvarchar](500) NULL,
	[StylesJson] [nvarchar](max) NULL,
	[TextsJson] [nvarchar](max) NULL,
	[PlaylistsJson] [nvarchar](max) NULL,
	[DiscountCodesJson] [nvarchar](max) NULL,
 CONSTRAINT [PK_ConfigurationKiosk] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- DashboardTab
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'DashboardTab')
CREATE TABLE [dbo].[DashboardTab](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TabId] [nvarchar](50) NOT NULL,
	[Name] [nvarchar](100) NULL,
	[IconCodePoint] [int] NULL,
	[IconFontFamily] [nvarchar](50) NULL,
	[WidgetsJson] [nvarchar](max) NULL,
	[DefaultFiltersJson] [nvarchar](max) NULL,
	[TabOrder] [int] NULL DEFAULT 0,
	[CreatedAt] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[OperatorId] [int] NULL,
	[IsActive] [bit] NULL DEFAULT 1,
 CONSTRAINT [PK_DashboardTab] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- Layout
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Layout')
CREATE TABLE [dbo].[Layout](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Description] [nvarchar](500) NULL,
	[LayoutJson] [nvarchar](max) NULL,
	[IsActive] [bit] NULL,
	[IsDefault] [bit] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[CreatedBy] [nvarchar](100) NULL,
	[BackgroundImage] [nvarchar](500) NULL,
	[BackgroundImageMedia] [int] NULL,
	[Opacity] [int] NULL,
	[Version] [int] NULL,
	[Category] [nvarchar](50) NULL,
	[Tags] [nvarchar](500) NULL,
	[PortraitLayoutId] [int] NULL,
 CONSTRAINT [PK_Layout] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- Media
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Media')
CREATE TABLE [dbo].[Media](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Title] [nvarchar](255) NULL,
	[FileName] [nvarchar](255) NULL,
	[Url] [nvarchar](500) NULL,
	[MediaType] [nvarchar](50) NULL,
	[MimeType] [nvarchar](100) NULL,
	[FileSize] [bigint] NULL,
	[MediaData] [varbinary](max) NULL,
	[Description] [nvarchar](500) NULL,
	[AltText] [nvarchar](255) NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[CreatedBy] [nvarchar](100) NULL,
	[IsActive] [bit] NULL,
	[Tags] [nvarchar](500) NULL,
 CONSTRAINT [PK_Media] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- Operator
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Operator')
CREATE TABLE [dbo].[Operator](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[OperatorId] [nvarchar](50) NULL,
	[FirstName] [nvarchar](100) NULL,
	[LastName] [nvarchar](100) NULL,
	[Email] [nvarchar](200) NULL,
	[PhoneNumber] [nvarchar](50) NULL,
	[IsActive] [bit] NULL,
	[HireDate] [datetime] NULL,
	[PIN] [nvarchar](10) NULL,
	[MaxDiscountPermitted] [money] NULL,
	[MaxRefundAmount] [money] NULL,
	[CanVoidTransactions] [bit] NULL,
	[CanAccessReports] [bit] NULL,
	[CanManageCash] [bit] NULL,
	[Notes] [nvarchar](1000) NULL,
	[LastLogin] [datetime] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_Operator] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- OperatorAssignedOperators_ConfigurationAssignedTPVs
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'OperatorAssignedOperators_ConfigurationAssignedTPVs')
CREATE TABLE [dbo].[OperatorAssignedOperators_ConfigurationAssignedTPVs](
	[AssignedTPVs] [int] NULL,
	[AssignedOperators] [int] NULL,
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
 CONSTRAINT [PK_OperatorAssignedOperators_ConfigurationAssignedTPVs] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- OperatorRole
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'OperatorRole')
CREATE TABLE [dbo].[OperatorRole](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[RoleName] [nvarchar](100) NULL,
	[Description] [nvarchar](500) NULL,
	[IsActive] [bit] NULL,
	[IsSystemRole] [bit] NULL,
	[CanProcessSales] [bit] NULL,
	[CanApplyDiscounts] [bit] NULL,
	[MaxDiscountPercentage] [money] NULL,
	[CanProcessRefunds] [bit] NULL,
	[MaxRefundAmount] [money] NULL,
	[CanVoidTransactions] [bit] NULL,
	[CanOpenCashDrawer] [bit] NULL,
	[CanManageCashRegister] [bit] NULL,
	[CanCountCash] [bit] NULL,
	[CanAccessReports] [bit] NULL,
	[CanViewSalesHistory] [bit] NULL,
	[CanManageInventory] [bit] NULL,
	[CanManageClients] [bit] NULL,
	[CanConfigureTPV] [bit] NULL,
	[CanManageOperators] [bit] NULL,
	[CanAccessSystemLogs] [bit] NULL,
	[CanPerformMaintenance] [bit] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[RolePrefix] [nvarchar](10) NULL,
 CONSTRAINT [PK_OperatorRole] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- OperatorRoleOperatorRoles_OperatorOperators
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'OperatorRoleOperatorRoles_OperatorOperators')
CREATE TABLE [dbo].[OperatorRoleOperatorRoles_OperatorOperators](
	[Operators] [int] NULL,
	[OperatorRoles] [int] NULL,
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
 CONSTRAINT [PK_OperatorRoleOperatorRoles_OperatorOperators] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- Sales
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Sales')
CREATE TABLE [dbo].[Sales](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[SaleDate] [datetime] NULL,
	[SaleNumber] [int] NULL,
	[InvoiceNumber] [nvarchar](100) NULL,
	[InvoiceId] [int] NULL,
	[ProductItem] [int] NULL,
	[Article] [int] NULL,
	[ArticleCode] [nvarchar](100) NULL,
	[ArticleDescription] [nvarchar](500) NULL,
	[CategoryDescription] [nvarchar](200) NULL,
	[Quantity] [money] NULL,
	[UnitPrice] [money] NULL,
	[UnitCost] [money] NULL,
	[Discount] [money] NULL,
	[DiscountPercentage] [money] NULL,
	[DiscountPercentageTicket] [money] NULL,
	[DiscountAmountTicket] [money] NULL,
	[TaxType] [int] NULL,
	[TaxRate] [money] NULL,
	[TableNumber] [int] NULL,
	[DiningArea] [nvarchar](200) NULL,
	[OrderNumber] [nvarchar](100) NULL,
	[IsDividedPayment] [bit] NULL,
	[PaymentIndex] [int] NULL,
	[AllocationPercentage] [money] NULL,
	[IsAllocatedSale] [bit] NULL,
	[TotalDivisions] [int] NULL,
	[Operator] [int] NULL,
	[OperatorName] [nvarchar](200) NULL,
	[PaymentMethod] [nvarchar](100) NULL,
	[PaymentDate] [datetime] NULL,
	[IsPaid] [bit] NULL,
	[Comments] [nvarchar](max) NULL,
	[Modifiers] [nvarchar](max) NULL,
	[IsCancelled] [bit] NULL,
	[CancelledDate] [datetime] NULL,
	[CancelReason] [nvarchar](500) NULL,
	[SessionId] [nvarchar](100) NULL,
	[SessionStart] [datetime] NULL,
	[DeviceId] [nvarchar](100) NULL,
	[DeviceName] [nvarchar](200) NULL,
	[CreatedAt] [datetime] NULL,
	[CreatedBy] [nvarchar](200) NULL,
	[STOREId] [nvarchar](100) NULL,
	[AccountDate] [date] NULL,
	[FamilyDescription] [nvarchar](200) NULL,
	[SubCategoryDescription] [nvarchar](200) NULL,
	[Turn] [int] NOT NULL DEFAULT 1,
 CONSTRAINT [PK_Sales] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- SalesItemModifiers
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SalesItemModifiers')
CREATE TABLE [dbo].[SalesItemModifiers](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[SalesId] [int] NULL,
	[ModifierId] [int] NULL,
	[ModifierItemNo] [int] NULL,
	[ArticleGroupModifierId] [int] NULL,
	[ArticleGroupModifierDescription] [nvarchar](200) NULL,
	[Description] [nvarchar](200) NULL,
	[ExtraPrice] [money] NULL,
 CONSTRAINT [PK_SalesItemModifiers] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- TableLayout
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TableLayout')
CREATE TABLE [dbo].[TableLayout](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Description] [nvarchar](500) NULL,
	[LayoutJson] [nvarchar](max) NULL,
	[IsActive] [bit] NULL,
	[IsDefault] [bit] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
	[CreatedBy] [nvarchar](100) NULL,
	[BackgroundImage] [nvarchar](500) NULL,
	[BackgroundImageMediaId] [int] NULL,
	[Version] [int] NULL,
	[Category] [nvarchar](50) NULL,
	[Tags] [nvarchar](500) NULL,
	[MaxCapacity] [int] NULL,
	[FloorPlan] [nvarchar](100) NULL,
	[DiningArea] [int] NULL,
 CONSTRAINT [PK_TableLayout] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- Theme
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Theme')
CREATE TABLE [dbo].[Theme](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[Description] [nvarchar](500) NULL,
	[IsGlobal] [bit] NULL,
	[IsActive] [bit] NULL,
	[IsDark] [bit] NULL,
	[PrimaryColor] [bigint] NULL,
	[SecondaryColor] [bigint] NULL,
	[BackgroundColor] [bigint] NULL,
	[SurfaceColor] [bigint] NULL,
	[ErrorColor] [bigint] NULL,
	[OnPrimaryColor] [bigint] NULL,
	[OnSecondaryColor] [bigint] NULL,
	[OnBackgroundColor] [bigint] NULL,
	[OnSurfaceColor] [bigint] NULL,
	[OnErrorColor] [bigint] NULL,
	[AccentColor] [bigint] NULL,
	[PrimaryLightColor] [bigint] NULL,
	[PrimaryDarkColor] [bigint] NULL,
	[SecondaryLightColor] [bigint] NULL,
	[SecondaryDarkColor] [bigint] NULL,
	[CardBackgroundColor] [bigint] NULL,
	[BorderColor] [bigint] NULL,
	[ShadowColor] [bigint] NULL,
	[OverlayColor] [bigint] NULL,
	[DividerColor] [bigint] NULL,
	[TextPrimaryColor] [bigint] NULL,
	[TextSecondaryColor] [bigint] NULL,
	[TextHintColor] [bigint] NULL,
	[TextDisabledColor] [bigint] NULL,
	[TextOnPrimaryColor] [bigint] NULL,
	[TextOnSecondaryColor] [bigint] NULL,
	[SuccessColor] [bigint] NULL,
	[WarningColor] [bigint] NULL,
	[InfoColor] [bigint] NULL,
	[ErrorLightColor] [bigint] NULL,
	[SuccessLightColor] [bigint] NULL,
	[WarningLightColor] [bigint] NULL,
	[InfoLightColor] [bigint] NULL,
	[TableOccupiedColor] [bigint] NULL,
	[TableProformaColor] [bigint] NULL,
	[TableFamiliesColor] [bigint] NULL,
	[TableEmptyColor] [bigint] NULL,
	[TablePaymentColor] [bigint] NULL,
	[TableBlockedColor] [bigint] NULL,
	[TableWithinTableColor] [bigint] NULL,
	[TableMarchColor] [bigint] NULL,
	[TraspasarPrimaryColor] [bigint] NULL,
	[TraspasarSecondaryColor] [bigint] NULL,
	[TraspasarBorderColor] [bigint] NULL,
	[JuntarPrimaryColor] [bigint] NULL,
	[JuntarSecondaryColor] [bigint] NULL,
	[JuntarHighlightColor] [bigint] NULL,
	[DarkYellowColor] [bigint] NULL,
	[DarkerGreenColor] [bigint] NULL,
	[AccentGreenColor] [bigint] NULL,
	[SoftRedColor] [bigint] NULL,
	[LightOrangeColor] [bigint] NULL,
	[LightBlueShadowColor] [bigint] NULL,
	[LightBlueBorderColor] [bigint] NULL,
	[MediumGrayColor] [bigint] NULL,
	[ButtonPrimaryColor] [bigint] NULL,
	[ButtonSecondaryColor] [bigint] NULL,
	[ButtonSuccessColor] [bigint] NULL,
	[ButtonWarningColor] [bigint] NULL,
	[ButtonErrorColor] [bigint] NULL,
	[ButtonDisabledColor] [bigint] NULL,
	[TextStyles] [nvarchar](max) NULL,
	[Configuration] [int] NULL,
	[CreatedDate] [datetime] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_Theme] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- ThemeConfiguration
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ThemeConfiguration')
CREATE TABLE [dbo].[ThemeConfiguration](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Configuration] [int] NULL,
	[ActiveTheme] [int] NULL,
	[IsGlobal] [bit] NULL,
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_ThemeConfiguration] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]
GO
-- VerifactuQueue
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'VerifactuQueue')
CREATE TABLE [dbo].[VerifactuQueue](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Invoice] [int] NULL,
	[Status] [nvarchar](20) NULL,
	[Payload] [nvarchar](max) NULL,
	[LastAttempt] [datetime] NULL,
	[Attempts] [int] NULL,
	[ResponseStatus] [int] NULL,
	[ResponseBody] [nvarchar](max) NULL,
 CONSTRAINT [PK_VerifactuQueue] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- WebSocketConfiguration
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'WebSocketConfiguration')
CREATE TABLE [dbo].[WebSocketConfiguration](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[Name] [nvarchar](100) NULL,
	[ServerUrl] [nvarchar](255) NULL,
	[IsActive] [bit] NULL,
	[KeepAliveInterval] [int] NULL,
	[ClientTimeoutInterval] [int] NULL,
	[EnableDetailedErrors] [bit] NULL,
	[AutoReconnect] [bit] NULL,
	[MaxReconnectAttempts] [int] NULL,
	[ReconnectDelay] [int] NULL,
	[AuthenticationToken] [nvarchar](max) NULL,
	[Description] [nvarchar](500) NULL,
	[LastConnectionTest] [datetime] NULL,
	[ConnectionStatus] [int] NULL,
	[LastError] [nvarchar](1000) NULL,
 CONSTRAINT [PK_WebSocketConfiguration] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- ZReports
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ZReports')
CREATE TABLE [dbo].[ZReports](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[ReportType] [nvarchar](1) NULL,
	[ReportNumber] [nvarchar](50) NULL,
	[ReportDate] [datetime] NULL,
	[PeriodStart] [datetime] NULL,
	[PeriodEnd] [datetime] NULL,
	[OperatorName] [nvarchar](200) NULL,
	[OperatorId] [nvarchar](50) NULL,
	[TerminalName] [nvarchar](100) NULL,
	[TerminalId] [nvarchar](50) NULL,
	[PointOfSalesName] [nvarchar](200) NULL,
	[CompanyName] [nvarchar](200) NULL,
	[CompanyTaxId] [nvarchar](50) NULL,
	[TotalTickets] [int] NULL,
	[TotalTicketsPaid] [int] NULL,
	[TotalTicketsVoided] [int] NULL,
	[TotalItemsSold] [int] NULL,
	[TotalSales] [money] NULL,
	[TotalTaxableBase] [money] NULL,
	[TotalTaxes] [money] NULL,
	[TotalDiscounts] [money] NULL,
	[TotalCash] [money] NULL,
	[TotalCard] [money] NULL,
	[TotalOtherPayments] [money] NULL,
	[OpeningCash] [money] NULL,
	[ClosingCash] [money] NULL,
	[CashDifference] [money] NULL,
	[TotalRefunds] [int] NULL,
	[TotalRefundAmount] [money] NULL,
	[TaxBreakdownJson] [nvarchar](max) NULL,
	[Status] [int] NULL,
	[IsPrinted] [bit] NULL,
	[PrintedAt] [datetime] NULL,
	[Notes] [nvarchar](1000) NULL,
	[Configuration] [int] NULL,
	[Operator] [int] NULL,
	[STOREId] [nvarchar](100) NULL,
	[AccountDate] [date] NULL,
	[Turn] [int] NULL,
	[SnapshotJson] [nvarchar](max) NULL,
	[SnapshotHash] [nvarchar](64) NULL,
 CONSTRAINT [PK_ZReports] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- ChangeLog
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ChangeLog')
CREATE TABLE [dbo].[ChangeLog](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TableName] [nvarchar](100) NOT NULL,
	[RecordId] [int] NOT NULL,
	[ChangeType] [int] NOT NULL,
	[ChangeData] [nvarchar](max) NULL,
	[SourceTERMId] [nvarchar](100) NOT NULL,
	[TargetTERMId] [nvarchar](100) NULL,
	[Status] [int] NOT NULL DEFAULT 0,
	[RetryCount] [int] NOT NULL DEFAULT 0,
	[CreatedAt] [datetime] NOT NULL DEFAULT GETDATE(),
	[SyncedAt] [datetime] NULL,
	[ErrorMessage] [nvarchar](max) NULL,
	[SourceSTOREId] [nvarchar](100) NULL,
	[TargetSTOREId] [nvarchar](100) NULL,
 CONSTRAINT [PK_ChangeLog] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- Integration
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Integration')
CREATE TABLE [dbo].[Integration](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[IntegrationKey] [nvarchar](100) NOT NULL,
	[Name] [nvarchar](200) NOT NULL,
	[Description] [nvarchar](500) NULL,
	[IsEnabled] [bit] NOT NULL DEFAULT 0,
	[ConfigJson] [nvarchar](max) NULL,
	[Status] [int] NOT NULL DEFAULT 0,
	[LastSyncAt] [datetime] NULL,
	[LastError] [nvarchar](max) NULL,
	[CreatedAt] [datetime] NULL DEFAULT GETDATE(),
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_Integration] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Integration_IntegrationKey] UNIQUE NONCLUSTERED 
(
	[IntegrationKey] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- ExternalDevice
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ExternalDevice')
CREATE TABLE [dbo].[ExternalDevice](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[DeviceType] [nvarchar](100) NOT NULL,
	[Name] [nvarchar](200) NOT NULL,
	[Description] [nvarchar](500) NULL,
	[IsEnabled] [bit] NOT NULL DEFAULT 0,
	[ConfigJson] [nvarchar](max) NULL,
	[Status] [int] NOT NULL DEFAULT 0,
	[LastError] [nvarchar](max) NULL,
	[CreatedAt] [datetime] NULL DEFAULT GETDATE(),
	[LastModified] [datetime] NULL,
 CONSTRAINT [PK_ExternalDevice] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- License
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'License')
CREATE TABLE [dbo].[License](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[CustomerNumber] [nvarchar](100) NOT NULL,
	[ActivationCode] [nvarchar](100) NOT NULL,
	[LicenseKey] [nvarchar](max) NULL,
	[ExpiryDate] [datetime] NULL,
	[Status] [nvarchar](50) NULL DEFAULT 'pending',
	[LastValidated] [datetime] NULL,
	[CreatedAt] [datetime] NULL DEFAULT GETDATE(),
	[HardwareId] [nvarchar](500) NULL,
	[IntegrityHash] [nvarchar](128) NULL,
	[CustomerName] [nvarchar](200) NULL,
	[Features] [nvarchar](max) NULL,
	[MaxDevices] [int] NULL,
	[CurrentDeviceCount] [int] NULL,
 CONSTRAINT [PK_License] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- SalesPerDay
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SalesPerDay')
CREATE TABLE [dbo].[SalesPerDay](
	[ID] [int] IDENTITY(1,1) NOT NULL,
	[AccountDate] [nvarchar](10) NOT NULL,
	[TotalSales] [decimal](18, 2) NOT NULL DEFAULT 0,
	[TicketCount] [int] NOT NULL DEFAULT 0,
	[ItemCount] [int] NOT NULL DEFAULT 0,
	[TotalCost] [decimal](18, 2) NOT NULL DEFAULT 0,
	[TotalDiscount] [decimal](18, 2) NOT NULL DEFAULT 0,
	[RefundCount] [int] NOT NULL DEFAULT 0,
	[RefundAmount] [decimal](18, 2) NOT NULL DEFAULT 0,
	[AvgTicket] [decimal](18, 2) NOT NULL DEFAULT 0,
	[OperatorBreakdownJson] [nvarchar](max) NULL,
	[CategoryBreakdownJson] [nvarchar](max) NULL,
	[DiningAreaBreakdownJson] [nvarchar](max) NULL,
	[PaymentMethodBreakdownJson] [nvarchar](max) NULL,
	[HourlyBreakdownJson] [nvarchar](max) NULL,
	[IsBackfilled] [int] NOT NULL DEFAULT 0,
	[Turn] [int] NOT NULL DEFAULT 1,
	[LastModified] [nvarchar](30) NULL,
 CONSTRAINT [PK_SalesPerDay] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
-- SyncLedger
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SyncLedger')
/****** Object:  Durable realtime sync schema ******/
IF OBJECT_ID('dbo.SyncLedger', 'U') IS NULL
BEGIN
	CREATE TABLE [dbo].[SyncLedger](
		[ChangeNo] [bigint] IDENTITY(1,1) NOT NULL,
		[EntityType] [nvarchar](64) NOT NULL,
		[EntityId] [nvarchar](128) NULL,
		[Scope] [nvarchar](64) NOT NULL,
		[Operation] [nvarchar](32) NOT NULL,
		[PayloadJson] [nvarchar](max) NOT NULL,
		[Digest] [nvarchar](128) NULL,
		[SourceTERMId] [nvarchar](128) NULL,
		[SourceRuntimeId] [nvarchar](128) NULL,
		[CreatedAtMs] [bigint] NOT NULL,
	 CONSTRAINT [PK_SyncLedger] PRIMARY KEY CLUSTERED ([ChangeNo] ASC)
	) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
-- SyncDeviceCursor
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SyncDeviceCursor')
IF OBJECT_ID('dbo.SyncDeviceCursor', 'U') IS NULL
BEGIN
	CREATE TABLE [dbo].[SyncDeviceCursor](
		[DeviceId] [nvarchar](128) NOT NULL,
		[TERMId] [nvarchar](128) NULL,
		[LastAckedChangeNo] [bigint] NOT NULL DEFAULT 0,
		[LastSentChangeNo] [bigint] NOT NULL DEFAULT 0,
		[Status] [nvarchar](32) NOT NULL DEFAULT N'offline',
		[LastSeenAtMs] [bigint] NULL,
		[UpdatedAtMs] [bigint] NOT NULL,
	 CONSTRAINT [PK_SyncDeviceCursor] PRIMARY KEY CLUSTERED ([DeviceId] ASC)
	) ON [PRIMARY]
END
GO
-- TableStateHistory
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'TableStateHistory')
IF OBJECT_ID('dbo.TableStateHistory', 'U') IS NULL
BEGIN
	CREATE TABLE [dbo].[TableStateHistory](
		[ID] [bigint] IDENTITY(1,1) NOT NULL,
		[TableId] [bigint] NOT NULL,
		[StateCounter] [bigint] NOT NULL,
		[SnapshotVersion] [bigint] NULL,
		[SnapshotClock] [nvarchar](64) NULL,
		[Digest] [nvarchar](128) NULL,
		[PayloadJson] [nvarchar](max) NOT NULL,
		[SourceTERMId] [nvarchar](128) NULL,
		[SourceRuntimeId] [nvarchar](128) NULL,
		[CreatedAtMs] [bigint] NOT NULL,
	 CONSTRAINT [PK_TableStateHistory] PRIMARY KEY CLUSTERED ([ID] ASC),
	 CONSTRAINT [UX_TableStateHistory_Table_StateCounter] UNIQUE ([TableId], [StateCounter])
	) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
-- SyncTableApplyCursor
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SyncTableApplyCursor')
IF OBJECT_ID('dbo.SyncTableApplyCursor', 'U') IS NULL
BEGIN
	CREATE TABLE [dbo].[SyncTableApplyCursor](
		[TableId] [bigint] NOT NULL,
		[LastAppliedChangeNo] [bigint] NOT NULL DEFAULT 0,
		[SourceTERMId] [nvarchar](128) NULL,
		[Digest] [nvarchar](128) NULL,
		[UpdatedAtMs] [bigint] NOT NULL,
	 CONSTRAINT [PK_SyncTableApplyCursor] PRIMARY KEY CLUSTERED ([TableId] ASC)
	) ON [PRIMARY]
END
GO
-- SyncOutbox
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SyncOutbox')
IF OBJECT_ID('dbo.SyncOutbox', 'U') IS NULL
BEGIN
	CREATE TABLE [dbo].[SyncOutbox](
		[ID] [bigint] IDENTITY(1,1) NOT NULL,
		[OwnerTERMId] [nvarchar](128) NOT NULL,
		[Channel] [nvarchar](64) NOT NULL,
		[DedupeKey] [nvarchar](256) NOT NULL,
		[PayloadJson] [nvarchar](max) NOT NULL,
		[CreatedAtMs] [bigint] NOT NULL,
		[UpdatedAtMs] [bigint] NOT NULL,
	 CONSTRAINT [PK_SyncOutbox] PRIMARY KEY CLUSTERED ([ID] ASC)
	) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
-- SyncTableLock
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SyncTableLock')
IF OBJECT_ID('dbo.SyncTableLock', 'U') IS NULL
BEGIN
	CREATE TABLE [dbo].[SyncTableLock](
		[TableId] [bigint] NOT NULL,
		[OwnerTERMId] [nvarchar](128) NOT NULL,
		[OwnerDeviceId] [nvarchar](128) NULL,
		[LockedAtMs] [bigint] NOT NULL,
		[ExpiresAtMs] [bigint] NULL,
		[UpdatedAtMs] [bigint] NOT NULL,
	 CONSTRAINT [PK_SyncTableLock] PRIMARY KEY CLUSTERED ([TableId] ASC)
	) ON [PRIMARY]
END
GO
-- SyncTermStat
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SyncTermStat')
IF OBJECT_ID('dbo.SyncTermStat', 'U') IS NULL
BEGIN
	CREATE TABLE [dbo].[SyncTermStat](
		[TERMId] [nvarchar](128) NOT NULL,
		[LastGeneratedSendNo] [bigint] NOT NULL DEFAULT 0,
		[LastReceivedSendNo] [bigint] NOT NULL DEFAULT 0,
		[UpdatedAtMs] [bigint] NOT NULL,
	 CONSTRAINT [PK_SyncTermStat] PRIMARY KEY CLUSTERED ([TERMId] ASC)
	) ON [PRIMARY]
END
GO
-- SyncSchemaVersion
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'SyncSchemaVersion')
IF OBJECT_ID('dbo.SyncSchemaVersion', 'U') IS NULL
BEGIN
	CREATE TABLE [dbo].[SyncSchemaVersion](
		[SchemaKey] [nvarchar](128) NOT NULL,
		[Version] [bigint] NOT NULL,
		[UpdatedAtMs] [bigint] NOT NULL,
	 CONSTRAINT [PK_SyncSchemaVersion] PRIMARY KEY CLUSTERED ([SchemaKey] ASC)
	) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleGroupModifierLanguage')
CREATE TABLE [dbo].[ArticleGroupModifierLanguage](
	[ArticleGroupModifierId] [int] NOT NULL,
	[Language] [nvarchar](10) NOT NULL,
	[Description] [nvarchar](500) NOT NULL,
	[LongDescription] [nvarchar](500) NULL,
 CONSTRAINT [PK_ArticleGroupModifierLanguage] PRIMARY KEY CLUSTERED ([ArticleGroupModifierId], [Language]),
 CONSTRAINT [FK_ArticleGroupModifierLanguage_ArticleGroupModifier]
  FOREIGN KEY([ArticleGroupModifierId]) REFERENCES [dbo].[ArticleGroupModifier] ([ID]) ON DELETE CASCADE
) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ArticleModifierItemLanguage')
CREATE TABLE [dbo].[ArticleModifierItemLanguage](
	[ArticleModifierItemId] [int] NOT NULL,
	[Language] [nvarchar](10) NOT NULL,
	[Description] [nvarchar](500) NOT NULL,
	[LongDescription] [nvarchar](500) NULL,
 CONSTRAINT [PK_ArticleModifierItemLanguage] PRIMARY KEY CLUSTERED ([ArticleModifierItemId], [Language]),
 CONSTRAINT [FK_ArticleModifierItemLanguage_ArticleModifierItem]
  FOREIGN KEY([ArticleModifierItemId]) REFERENCES [dbo].[ArticleModifierItem] ([ID]) ON DELETE CASCADE
) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'NamedTicketDesign')
CREATE TABLE [dbo].[NamedTicketDesign](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[DesignKey] [nvarchar](100) NOT NULL,
	[Name] [nvarchar](100) NOT NULL,
	[TicketType] [int] NOT NULL,
	[ConfigJson] [nvarchar](max) NOT NULL,
	[IsActive] [bit] NOT NULL DEFAULT 1,
	[IsBuiltIn] [bit] NOT NULL DEFAULT 0,
	[Revision] [int] NOT NULL DEFAULT 1,
	[CreatedAt] [datetime2] NULL,
	[UpdatedAt] [datetime2] NULL,
 CONSTRAINT [PK_NamedTicketDesign] PRIMARY KEY CLUSTERED ([ID]),
 CONSTRAINT [UX_NamedTicketDesign_Key] UNIQUE ([DesignKey])
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'StorePrinterDescriptor')
CREATE TABLE [dbo].[StorePrinterDescriptor](
	[SharedPrinterId] [uniqueidentifier] NOT NULL,
	[OwnerTERMId] [nvarchar](100) NOT NULL,
	[Name] [nvarchar](200) NOT NULL,
	[IsActive] [bit] NOT NULL DEFAULT 1,
	[IsRetired] [bit] NOT NULL DEFAULT 0,
	[LastSeenAt] [datetime2] NULL,
	[Revision] [int] NOT NULL DEFAULT 1,
 CONSTRAINT [PK_StorePrinterDescriptor] PRIMARY KEY CLUSTERED ([SharedPrinterId])
) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'StorePrinterTicketProfile')
CREATE TABLE [dbo].[StorePrinterTicketProfile](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[SharedPrinterId] [uniqueidentifier] NOT NULL,
	[TicketType] [int] NOT NULL,
	[TicketDesignId] [int] NULL,
	[IsEnabled] [bit] NOT NULL DEFAULT 1,
	[IsDefault] [bit] NOT NULL DEFAULT 0,
 CONSTRAINT [PK_StorePrinterTicketProfile] PRIMARY KEY CLUSTERED ([ID]),
 CONSTRAINT [UX_StorePrinterTicketProfile_PrinterType] UNIQUE ([SharedPrinterId], [TicketType]),
 CONSTRAINT [FK_StorePrinterTicketProfile_Printer] FOREIGN KEY ([SharedPrinterId]) REFERENCES [dbo].[StorePrinterDescriptor]([SharedPrinterId]),
 CONSTRAINT [FK_StorePrinterTicketProfile_Design] FOREIGN KEY ([TicketDesignId]) REFERENCES [dbo].[NamedTicketDesign]([ID])
) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrintRouteTemplate')
CREATE TABLE [dbo].[PrintRouteTemplate](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[TemplateKey] [nvarchar](100) NOT NULL,
	[Name] [nvarchar](100) NOT NULL,
	[Description] [nvarchar](500) NULL,
	[IsActive] [bit] NOT NULL DEFAULT 1,
	[IsGlobalDefault] [bit] NOT NULL DEFAULT 0,
	[Revision] [int] NOT NULL DEFAULT 1,
	[CreatedAt] [datetime2] NULL,
	[UpdatedAt] [datetime2] NULL,
 CONSTRAINT [PK_PrintRouteTemplate] PRIMARY KEY CLUSTERED ([ID]),
 CONSTRAINT [UX_PrintRouteTemplate_Key] UNIQUE ([TemplateKey])
) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrintRouteDestination')
CREATE TABLE [dbo].[PrintRouteDestination](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[PrintRouteTemplateId] [int] NOT NULL,
	[SharedPrinterId] [uniqueidentifier] NOT NULL,
	[CopyCount] [int] NOT NULL DEFAULT 1,
	[KitchenTicketDesignId] [int] NULL,
 CONSTRAINT [PK_PrintRouteDestination] PRIMARY KEY CLUSTERED ([ID]),
 CONSTRAINT [CK_PrintRouteDestination_CopyCount] CHECK ([CopyCount] >= 1),
 CONSTRAINT [UX_PrintRouteDestination_TemplatePrinter] UNIQUE ([PrintRouteTemplateId], [SharedPrinterId]),
 CONSTRAINT [FK_PrintRouteDestination_Template] FOREIGN KEY ([PrintRouteTemplateId]) REFERENCES [dbo].[PrintRouteTemplate]([ID]),
 CONSTRAINT [FK_PrintRouteDestination_Printer] FOREIGN KEY ([SharedPrinterId]) REFERENCES [dbo].[StorePrinterDescriptor]([SharedPrinterId]),
 CONSTRAINT [FK_PrintRouteDestination_Design] FOREIGN KEY ([KitchenTicketDesignId]) REFERENCES [dbo].[NamedTicketDesign]([ID])
) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrintRouteDestinationDepartment')
CREATE TABLE [dbo].[PrintRouteDestinationDepartment](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[PrintRouteDestinationId] [int] NOT NULL,
	[DepartmentId] [int] NOT NULL,
 CONSTRAINT [PK_PrintRouteDestinationDepartment] PRIMARY KEY CLUSTERED ([ID]),
 CONSTRAINT [UX_PrintRouteDestinationDepartment] UNIQUE ([PrintRouteDestinationId], [DepartmentId]),
 CONSTRAINT [FK_PrintRouteDestinationDepartment_Destination] FOREIGN KEY ([PrintRouteDestinationId]) REFERENCES [dbo].[PrintRouteDestination]([ID]),
 CONSTRAINT [FK_PrintRouteDestinationDepartment_Department] FOREIGN KEY ([DepartmentId]) REFERENCES [dbo].[ArticleCategory]([ID])
) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PrintRouteDestinationArticle')
CREATE TABLE [dbo].[PrintRouteDestinationArticle](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[PrintRouteDestinationId] [int] NOT NULL,
	[ArticleId] [int] NOT NULL,
 CONSTRAINT [PK_PrintRouteDestinationArticle] PRIMARY KEY CLUSTERED ([ID]),
 CONSTRAINT [UX_PrintRouteDestinationArticle] UNIQUE ([PrintRouteDestinationId], [ArticleId]),
 CONSTRAINT [FK_PrintRouteDestinationArticle_Destination] FOREIGN KEY ([PrintRouteDestinationId]) REFERENCES [dbo].[PrintRouteDestination]([ID]),
 CONSTRAINT [FK_PrintRouteDestinationArticle_Article] FOREIGN KEY ([ArticleId]) REFERENCES [dbo].[ProductItem]([ID])
) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'DiningAreaPrintRoute')
CREATE TABLE [dbo].[DiningAreaPrintRoute](
	[ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL,
	[DiningAreaId] [int] NOT NULL,
	[PrintRouteTemplateId] [int] NOT NULL,
 CONSTRAINT [PK_DiningAreaPrintRoute] PRIMARY KEY CLUSTERED ([ID]),
 CONSTRAINT [UX_DiningAreaPrintRoute_DiningArea] UNIQUE ([DiningAreaId]),
 CONSTRAINT [FK_DiningAreaPrintRoute_DiningArea] FOREIGN KEY ([DiningAreaId]) REFERENCES [dbo].[DiningArea]([ID]),
 CONSTRAINT [FK_DiningAreaPrintRoute_Template] FOREIGN KEY ([PrintRouteTemplateId]) REFERENCES [dbo].[PrintRouteTemplate]([ID])
) ON [PRIMARY]
GO

-- __SchemaVersion (migration tracking)
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = '__SchemaVersion')
CREATE TABLE [dbo].[__SchemaVersion](
	[Version] [int] NOT NULL PRIMARY KEY,
	[Description] [nvarchar](500) NOT NULL,
	[AppliedOn] [datetime2] NOT NULL DEFAULT GETDATE()
)
GO

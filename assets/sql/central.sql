-- Central Server Schema
-- This creates the central management database tables

-- Clients table: stores registered TPV store clients  
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CentralClients')
BEGIN
    CREATE TABLE [dbo].[CentralClients] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [ClientId] [nvarchar](100) NOT NULL,
        [Port] [int] NOT NULL,
        [ApiKey] [nvarchar](256) NOT NULL,
        [DatabaseName] [nvarchar](200) NOT NULL,
        [DisplayName] [nvarchar](200) NULL,
        [IsActive] [bit] NOT NULL DEFAULT 1,
        [CreatedAt] [datetime] NOT NULL DEFAULT GETDATE(),
        [LastConnectedAt] [datetime] NULL,
        [LastSyncAt] [datetime] NULL,
        [Notes] [nvarchar](1000) NULL,
        CONSTRAINT [UQ_CentralClients_ClientId] UNIQUE ([ClientId]),
        CONSTRAINT [UQ_CentralClients_Port] UNIQUE ([Port])
    );
END
GO

-- Connection log table: tracks client connections
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ConnectionLog')
BEGIN
    CREATE TABLE [dbo].[ConnectionLog] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [ClientId] [nvarchar](100) NOT NULL,
        [ConnectedAt] [datetime] NOT NULL DEFAULT GETDATE(),
        [DisconnectedAt] [datetime] NULL,
        [RemoteAddress] [nvarchar](100) NULL,
        [DeviceId] [nvarchar](100) NULL,
        [Status] [nvarchar](50) NULL
    );
END
GO

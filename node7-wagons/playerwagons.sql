CREATE TABLE IF NOT EXISTS `node7_wagons` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `citizenid` VARCHAR(50) NOT NULL,
    `wagonid` VARCHAR(16) NOT NULL,
    `model` VARCHAR(64) NOT NULL,
    `name` VARCHAR(64) NOT NULL,
    `storage` INT UNSIGNED NOT NULL DEFAULT 50,
    `weight` INT UNSIGNED NOT NULL DEFAULT 500000,
    `active` TINYINT(1) NOT NULL DEFAULT 0,
    `network_id` INT UNSIGNED NOT NULL DEFAULT 0,
    `locked` TINYINT(1) NOT NULL DEFAULT 0,
    `keys` LONGTEXT NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `node7_wagons_wagonid_unique` (`wagonid`),
    KEY `node7_wagons_citizenid_index` (`citizenid`),
    KEY `node7_wagons_active_index` (`citizenid`, `active`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

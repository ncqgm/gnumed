-- ==============================================================
-- GNUmed database schema change script
--
-- License: GPL v2 or later
-- Author: karsten.hilbert@gmx.net
-- 
-- ==============================================================
-- force terminate + exit(3) on errors if non-interactive
\set ON_ERROR_STOP 1
set default_transaction_read_only to off;
--set check_function_bodies to on;

-- --------------------------------------------------------------
-- explicitely grant database group because
-- transfer_users() couldn't now about this
-- new user just yet
GRANT "gnumed_v24" TO "gm-admin" WITH ADMIN OPTION;

-- schema .gm
GRANT USAGE ON SCHEMA gm TO "gm-admin";

GRANT SELECT ON TABLE gm.obj_export_passphrase TO "gm-admin";

-- --------------------------------------------------------------
select gm.log_script_insertion('v24-adjust_gm-admin_role.sql', 'v24');

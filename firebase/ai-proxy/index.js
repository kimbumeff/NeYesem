'use strict';
const {initializeApp}=require('firebase-admin/app');
const {getAuth}=require('firebase-admin/auth');
const {getFirestore}=require('firebase-admin/firestore');
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {defineSecret}=require('firebase-functions/params');
const {execute}=require('./proxy');
initializeApp();
const apiKey=defineSecret('NEYESEM_AI_PROVIDER_KEY');
exports.kitchenAssistant=onCall({enforceAppCheck:true, maxInstances:2, concurrency:5, timeoutSeconds:55,secrets:[apiKey]},async req=>{
  try {
    return await execute(req,{db:getFirestore(),getUser:id=>getAuth().getUser(id),key:apiKey.value(),enabled:process.env.AI_ENABLED==='true',
      environment:process.env.APPLE_RECEIPT_ENVIRONMENT,
      cap:Number(process.env.AI_MONTHLY_REQUEST_LIMIT),
      perDay:Number(process.env.AI_DAILY_USER_LIMIT),
      perMinute:Number(process.env.AI_MINUTE_USER_LIMIT),
      budgetMicros:Number(process.env.AI_MONTHLY_USD_MICROS),
      perRequestMicros:Number(process.env.AI_WORST_CASE_USD_MICROS)});
  } catch(error) {
    if(error instanceof HttpsError) throw error;
    throw new HttpsError('unavailable','Request not available');
  }
});

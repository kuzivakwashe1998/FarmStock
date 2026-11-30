import i18n from 'i18next';
import { initReactI18next } from 'react-i18next';
void i18n.use(initReactI18next).init({resources:{en:{translation:{product:{name:'FarmStock ZW',tagline:'Agricultural operations and inventory accountability'},offline:{saved:'Saved on this device',connected:'All changes synced'}}}},lng:'en',fallbackLng:'en',interpolation:{escapeValue:false}});
export default i18n;

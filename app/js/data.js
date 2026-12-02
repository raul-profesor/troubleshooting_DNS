/* ===========================================================================
   Datos del Campeonato Mundial de Ironman
   ===========================================================================

   Top 10 de los campeones mundialesIRONMAN (hombre) por numero de titulos,
   y top 10 de las campeonas (mujeres) por el mismo criterio.

   Fuente de los datos:
     https://en.wikipedia.org/wiki/Ironman_World_Championship

   Las fotos de los atletas estan en /img/ y su atribucion y licencia en
   /img/manifest.json y en CREDITS.md.

   Los dos atletas sin fotografia disponible en Wikimedia Commons (Lori
   Bowden y Sylviane Puntous) se muestran con una tarjeta de iniciales:
   el campo "photo" va vacio y la tarjeta se genera al vuelo.
   =========================================================================== */

// --- RecORDS DE CURSO (Kailua-Kona, Hawaii) --------------------------------
const COURSE_RECORDS = {
  men: {
    swimmer: { name: 'Sam Askey-Doran', country: 'AUS', time: '45:43', year: 2024 },
    biker: { name: 'Sam Laidlow', country: 'FRA', time: '3:57:22', year: 2024 },
    runner: { name: 'Gustav Iden', country: 'NOR', time: '2:36:15', year: 2022 },
    overall: { name: 'Patrick Lange', country: 'GER', time: '7:35:53', year: 2024 },
  },
  women: {
    swimmer: { name: 'Lucy Charles-Barclay', country: 'GBR', time: '48:14', year: 2018 },
    biker: { name: 'Daniela Ryf', country: 'SUI', time: '4:26:07', year: 2018 },
    runner: { name: 'Kat Matthews', country: 'GBR', time: '2:47:23', year: 2025 },
    overall: { name: 'Lucy Charles-Barclay', country: 'GBR', time: '8:24:31', year: 2023 },
  },
};

// --- TOP 10 HOMBRES (por numero de titulos) --------------------------------
const MEN = [
  {
    name: 'Dave Scott',
    country: 'USA',
    titles: 6,
    photo: 'dave-scott.jpg',
    wins: [
      { year: 1980, time: '9:24:33' },
      { year: 1982, time: '9:08:23' },
      { year: 1983, time: '9:05:57' },
      { year: 1984, time: '8:54:20' },
      { year: 1986, time: '8:28:37' },
      { year: 1987, time: '8:34:13' },
    ],
  },
  {
    name: 'Mark Allen',
    country: 'USA',
    titles: 6,
    photo: 'mark-allen.jpg',
    wins: [
      { year: 1989, time: '8:09:14' },
      { year: 1990, time: '8:28:17' },
      { year: 1991, time: '8:18:32' },
      { year: 1992, time: '8:09:08' },
      { year: 1993, time: '8:07:45' },
      { year: 1995, time: '8:20:34' },
    ],
  },
  {
    name: 'Craig Alexander',
    country: 'AUS',
    titles: 3,
    photo: 'craig-alexander.jpg',
    wins: [
      { year: 2008, time: '8:17:45' },
      { year: 2009, time: '8:20:21' },
      { year: 2011, time: '8:03:56' },
    ],
  },
  {
    name: 'Jan Frodeno',
    country: 'GER',
    titles: 3,
    photo: 'jan-frodeno.jpeg',
    wins: [
      { year: 2015, time: '8:14:40' },
      { year: 2016, time: '8:06:30' },
      { year: 2019, time: '7:51:13' },
    ],
  },
  {
    name: 'Patrick Lange',
    country: 'GER',
    titles: 3,
    photo: 'patrick-lange.jpg',
    wins: [
      { year: 2017, time: '8:01:40' },
      { year: 2018, time: '7:52:39' },
      { year: 2024, time: '7:35:53' },
    ],
  },
  {
    name: 'Peter Reid',
    country: 'CAN',
    titles: 3,
    photo: null,
    wins: [
      { year: 1998, time: '8:24:20' },
      { year: 2000, time: '8:21:01' },
      { year: 2003, time: '8:22:35' },
    ],
  },
  {
    name: 'Chris McCormack',
    country: 'AUS',
    titles: 2,
    photo: 'chris-mccormack.jpg',
    wins: [
      { year: 2007, time: '8:15:34' },
      { year: 2010, time: '8:10:37' },
    ],
  },
  {
    name: 'Luc Van Lierde',
    country: 'BEL',
    titles: 2,
    photo: 'luc-van-lierde.jpg',
    wins: [
      { year: 1996, time: '8:04:08' },
      { year: 1999, time: '8:17:17' },
    ],
  },
  {
    name: 'Normann Stadler',
    country: 'GER',
    titles: 2,
    photo: 'normann-stadler.jpg',
    wins: [
      { year: 2004, time: '8:33:29' },
      { year: 2006, time: '8:11:58' },
    ],
  },
  {
    name: 'Scott Tinley',
    country: 'USA',
    titles: 2,
    photo: 'scott-tinley.jpg',
    wins: [
      { year: 1982, time: '9:19:41' },
      { year: 1985, time: '8:50:54' },
    ],
  },
];

// --- TOP 10 MUJERES (por numero de titulos) --------------------------------
const WOMEN = [
  {
    name: 'Paula Newby-Fraser',
    country: 'ZIM',
    titles: 8,
    photo: 'paula-newby-fraser.jpg',
    wins: [
      { year: 1986, time: '9:49:14' },
      { year: 1988, time: '9:01:01' },
      { year: 1989, time: '9:00:56' },
      { year: 1991, time: '9:07:52' },
      { year: 1992, time: '8:55:28' },
      { year: 1993, time: '8:58:23' },
      { year: 1994, time: '9:20:14' },
      { year: 1996, time: '9:06:49' },
    ],
  },
  {
    name: 'Natascha Badmann',
    country: 'SUI',
    titles: 6,
    photo: 'natascha-badmann.jpg',
    wins: [
      { year: 1998, time: '9:24:16' },
      { year: 2000, time: '9:26:17' },
      { year: 2001, time: '9:28:37' },
      { year: 2002, time: '9:07:54' },
      { year: 2004, time: '9:50:04' },
      { year: 2005, time: '9:09:30' },
    ],
  },
  {
    name: 'Daniela Ryf',
    country: 'SUI',
    titles: 5,
    photo: 'daniela-ryf.jpg',
    wins: [
      { year: 2015, time: '8:57:57' },
      { year: 2016, time: '8:46:46' },
      { year: 2017, time: '8:50:47' },
      { year: 2018, time: '8:26:18' },
      { year: 2021, time: '8:34:59' },
    ],
  },
  {
    name: 'Chrissie Wellington',
    country: 'GBR',
    titles: 4,
    photo: 'chrissie-wellington.jpg',
    wins: [
      { year: 2007, time: '9:08:45' },
      { year: 2008, time: '9:06:23' },
      { year: 2009, time: '8:54:02' },
      { year: 2011, time: '8:55:08' },
    ],
  },
  {
    name: 'Mirinda Carfrae',
    country: 'AUS',
    titles: 3,
    photo: 'mirinda-carfrae.jpg',
    wins: [
      { year: 2010, time: '8:58:36' },
      { year: 2013, time: '8:52:14' },
      { year: 2014, time: '9:00:55' },
    ],
  },
  {
    name: 'Erin Baker',
    country: 'NZL',
    titles: 2,
    photo: 'erin-baker.jpg',
    wins: [
      { year: 1987, time: '9:35:25' },
      { year: 1990, time: '9:13:42' },
    ],
  },
  {
    name: 'Lori Bowden',
    country: 'CAN',
    titles: 2,
    photo: null,
    wins: [
      { year: 1999, time: '9:13:02' },
      { year: 2003, time: '9:11:55' },
    ],
  },
  {
    name: 'Sylviane Puntous',
    country: 'CAN',
    titles: 2,
    photo: null,
    wins: [
      { year: 1983, time: '10:43:36' },
      { year: 1984, time: '10:25:13' },
    ],
  },
  {
    name: 'Anne Haug',
    country: 'GER',
    titles: 1,
    photo: 'anne-haug.jpg',
    wins: [{ year: 2019, time: '8:40:10' }],
  },
  {
    name: 'Chelsea Sodaro',
    country: 'USA',
    titles: 1,
    photo: 'chelsea-sodaro.jpg',
    wins: [{ year: 2022, time: '8:33:46' }],
  },
];

// --- Banderas (SVG embebido, sin CDN) ---------------------------------------
// Se generan como emoji de la bandera: no dependen de ninguna fuente externa
// ni de la red. Es la opcion mas robusta para un laboratorio donde el DNS
// puede estar roto.
const COUNTRY_NAMES = {
  USA: 'Estados Unidos',
  AUS: 'Australia',
  GER: 'Alemania',
  BEL: 'Bélgica',
  CAN: 'Canadá',
  SUI: 'Suiza',
  ZIM: 'Zimbabue',
  NZL: 'Nueva Zelanda',
  GBR: 'Reino Unido',
  NOR: 'Noruega',
  FRA: 'Francia',
  DEN: 'Dinamarca',
  ESP: 'España',
  ITA: 'Italia',
  BRA: 'Brasil',
};
